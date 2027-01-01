[English](10-tutorial-pong.md) | [Español](10-tutorial-pong.es.md) | **Français**

# Tutoriel : Pong

Pong est le jeu complet le plus simple qui soit : deux raquettes, une balle, un
score. C'est donc un bon premier projet, car presque tout ce que vous
devez apprendre concerne *le fonctionnement de la console*, pas celui du jeu. Dans ce
chapitre, vous le construisez en huit petites étapes, et après la plupart d'entre elles vous
avez un programme qui se compile et affiche quelque chose de nouveau à l'écran.

Vous rencontrerez le modèle de trame (`game_loop()`), le dessin sans aucune
texture (`rectfill()` et `print()`), la lecture de deux manettes, une petite machine
à états, la collision entre boîtes, un adversaire contrôlé par l'ordinateur, et des effets
sonores. Le jeu terminé se trouve dans
[`examples/pong/pong.lua`](examples/pong/pong.lua).

> [!NOTE]
> Tout ce qui suit a été vérifié en compilant avec v32lua `20270101-release`.

## Sommaire

- [Le modèle de trame en deux minutes](#le-modèle-de-trame-en-deux-minutes)
- [Étape 1 : un terrain vide](#étape-1--un-terrain-vide)
- [Étape 2 : les raquettes et deux manettes](#étape-2--les-raquettes-et-deux-manettes)
- [Étape 3 : une balle qui rebondit sur les murs](#étape-3--une-balle-qui-rebondit-sur-les-murs)
- [Étape 4 : collisions avec les raquettes, angles et accélération](#étape-4--collisions-avec-les-raquettes-angles-et-accélération)
- [Étape 5 : états, service et score](#étape-5--états-service-et-score)
- [Étape 6 : un adversaire contrôlé par l'ordinateur](#étape-6--un-adversaire-contrôlé-par-lordinateur)
- [Étape 7 : effets sonores](#étape-7--effets-sonores)
- [Étape 8 : un peu de ménage, ou ce que coûte un score](#étape-8--un-peu-de-ménage-ou-ce-que-coûte-un-score)
- [Le listing complet](#le-listing-complet)
- [Compilez-le](#compilez-le)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

## Le modèle de trame en deux minutes

Une Vircon32 dessine 60 trames par seconde. Le CPU exécute 15 millions de cycles par
seconde, donc une trame représente **250 000 cycles** de travail, et le GPU peut remplir
environ neuf écrans de pixels pendant ce temps (les chiffres sont dans l'
[aide-mémoire du système](../asmref.fr.md#aide-mémoire-du-système)). Rien de
ce que vous dessinez ne reste à l'écran tout seul : le schéma habituel consiste à effacer l'écran
et à tout redessiner, à chaque trame.

v32lua vous donne deux façons d'organiser cela. Dans ce tutoriel, nous utilisons la
plus simple : définir une fonction appelée `game_loop()`, et le compilateur
fournit la boucle qui l'entoure.

```mermaid
flowchart TD
    A["mise sous tension"] --> B["les variables globales sont initialisées"]
    B --> C["init() s'exécute une fois, si vous l'avez écrite"]
    C --> D["game_loop()"]
    D --> E["WAIT : dormir jusqu'au début de la trame suivante"]
    E --> D
```

Le `WAIT` est ce qui maintient le jeu à 60 trames par seconde : votre fonction
fait son travail, puis le CPU reste inactif jusqu'à ce que la console commence la trame
suivante. Si votre fonction a un jour besoin de plus de 250 000 cycles, le `WAIT`
arrive simplement en retard, et le jeu ralentit. (L'alternative est d'écrire
`main()` et votre propre `while true do ... system.wait() end` ; voir
[06-game-loop-and-timing.md](06-game-loop-and-timing.fr.md) pour les deux, et
pour la façon de mesurer votre consommation de cycles avec `system.cycles()`.)

Deux conséquences façonnent tout le code de ce chapitre :

* **Le temps se compte en trames.** Il n'y a pas d'horloge par laquelle multiplier. Une
  vitesse est en « pixels par trame », un délai en « trames à attendre ». Comme la
  console tourne toujours à 60 trames par seconde, c'est exact, et bien plus
  simple que le code à delta de temps des autres plateformes.
* **Un appel, une trame.** `game_loop()` doit *mettre à jour* le jeu puis
  le *dessiner*, rapidement, et se terminer. Ne bouclez jamais à l'intérieur en attendant
  qu'il se passe quelque chose ; l'écran ne serait pas redessiné.

## Étape 1 : un terrain vide

Commencez par le plus petit programme qui affiche quelque chose :

```lua
--#title "Pong"

SCREEN_W = 640
SCREEN_H = 360

function game_loop()
    ioports.gpu.clear(0xFF281810)           -- fond bleu foncé (0xAABBGGRR : le bleu vaut 0x28)

    -- ligne centrale en pointillés : tirets de 12 px tous les 24 px
    for y = 0, SCREEN_H - 1, 24 do
        rectfill(318, y, 321, y + 11, 0xFF606060)
    end
end
```

Ce qui se passe :

* `--#title "Pong"` est une **indication** : un commentaire Lua que v32lua lit comme
  métadonnée de la cartouche. Il devient le titre dans le XML de la cartouche. (D'autres
  indications apparaissent plus loin ; elles sont toutes dans
  [04-build-pipeline.md](04-build-pipeline.fr.md).)
* `SCREEN_W` et `SCREEN_H` sont des variables globales ordinaires. Lua n'a pas de
  constantes ; les écrire en majuscules n'est qu'une convention. L'écran de
  Vircon32 fait 640 sur 360 pixels.
* `ioports.gpu.clear(color)` fixe la couleur d'effacement et efface l'écran.
  Les couleurs sont des mots de 32 bits dans l'ordre `0xAABBGGRR` : alpha, bleu,
  vert, rouge. Le canal rouge est l'octet de *poids faible*, ce qui surprend ceux
  qui sont habitués à `#RRGGBB`. Ainsi `0xFF281810` est opaque, avec un bleu à `0x28`, un vert
  à `0x18` et un rouge à `0x10` : un bleu foncé.
* `rectfill(x1, y1, x2, y2, color)` remplit un rectangle entre deux
  coins, **tous deux inclus**. `rectfill(318, y, 321, y + 11)` fait 4
  pixels de large (318, 319, 320, 321) et 12 de haut. Sans argument de couleur,
  le rectangle est blanc opaque. Aucune texture n'est nécessaire : `rectfill()`
  emprunte un pixel blanc au BIOS et l'étire.
* La boucle `for y = 0, SCREEN_H - 1, 24` est un `for` numérique normal avec
  un pas.

**Vous devriez maintenant voir** un écran bleu foncé avec une ligne grise en pointillés au
milieu, et rien qui bouge. C'est le modèle de trame à l'œuvre : la
fonction s'exécute 60 fois par seconde et redessine la même image à chaque fois.

> [!TIP]
> Les couleurs littérales comme `0xFF606060` sont écrites directement dans
> l'appel. Une couleur gardée dans une *variable* est plus délicate, car les nombres Lua
> sont des flottants 32 bits et ne peuvent pas contenir exactement tous les mots de couleur de 32 bits. Quand
> vous avez besoin d'une couleur calculée, utilisez `rgba(r, g, b)` ; voir
> [07-graphics.md](07-graphics.fr.md). Pong se contente de littéraux.

## Étape 2 : les raquettes et deux manettes

Divisez maintenant la trame en deux tâches, `update()` et `draw()`, et ajoutez les
raquettes.

```lua
PADDLE_W     = 10
PADDLE_H     = 64
PADDLE_SPEED = 6
MARGIN       = 24
LEFT_X       = MARGIN
RIGHT_X      = SCREEN_W - MARGIN - PADDLE_W

paddle_y = { 148, 148 }       -- bord supérieur de chaque raquette (indice = joueur)

function move_paddle(player, dir)
    local y = paddle_y[player] + dir * PADDLE_SPEED
    if y < 0 then y = 0 end
    if y > SCREEN_H - PADDLE_H then y = SCREEN_H - PADDLE_H end
    paddle_y[player] = y
end

function read_dir(player)
    local pad = player - 1                  -- joueur 1 -> manette 0
    local dir = 0
    if btn(2, pad) then dir = dir - 1 end   -- Haut
    if btn(3, pad) then dir = dir + 1 end   -- Bas
    return dir
end

function update()
    move_paddle(1, read_dir(1))
    move_paddle(2, read_dir(2))
end

function draw()
    ioports.gpu.clear(0xFF281810)
    for y = 0, SCREEN_H - 1, 24 do
        rectfill(318, y, 321, y + 11, 0xFF606060)
    end
    rectfill(LEFT_X,  paddle_y[1], LEFT_X  + PADDLE_W - 1, paddle_y[1] + PADDLE_H - 1)
    rectfill(RIGHT_X, paddle_y[2], RIGHT_X + PADDLE_W - 1, paddle_y[2] + PADDLE_H - 1)
end

function game_loop()
    update()
    draw()
end
```

(Les constantes `SCREEN_W` et `SCREEN_H` de l'étape 1 restent telles quelles.)

* **Pourquoi `update()` et `draw()` sont séparées.** `game_loop()` n'est que
  le liant. Séparer logique et dessin permet de changer l'apparence de
  quelque chose sans toucher à son comportement et, comme nous le
  verrons à l'étape 5, le dessin peut dépendre de l'état pendant que la logique
  reste ordonnée.
* **Les tables commencent à 1.** `paddle_y = { 148, 148 }` crée une table dont
  les éléments sont `paddle_y[1]` et `paddle_y[2]`, si bien qu'un numéro de joueur peut
  l'indexer directement. (L'indice 0 fonctionne aussi comme clé ordinaire si jamais vous en
  avez besoin.)
* **`btn(id, pad)`** est vrai tant qu'un bouton est maintenu. Les identifiants suivent
  l'ordre du matériel : 0 Gauche, 1 Droite, 2 Haut, 3 Bas, 4 Start, 5 A, 6 B, 7 X,
  8 Y, 9 L, 10 R. Le second argument choisit l'une des quatre manettes
  (0 à 3), donc le joueur 1 est la manette 0 et le joueur 2 la manette 1. Lire
  une manette non branchée devrait simplement donner « non appuyé ».
  Plus de détails sur les entrées dans
  [08-input.md](08-input.fr.md).
* **Bornage.** Le `y` de la raquette est son bord supérieur, donc la plus grande
  valeur raisonnable est `SCREEN_H - PADDLE_H`. Borner la nouvelle position
  après le déplacement est plus simple et plus sûr que de vérifier avant.
* **Encore des coins inclus.** Une raquette en `y` couvre les lignes
  `y` à `y + PADDLE_H - 1`. Oublier le `- 1` dessine chaque boîte un
  pixel trop grande ; c'est l'erreur classique avec `rectfill()`.

**Vous devriez maintenant voir** deux barres blanches à gauche et à droite. Haut et
Bas sur la manette 0 déplacent celle de gauche ; sur la manette 1, celle de droite. Elles
s'arrêtent en haut et en bas de l'écran.

## Étape 3 : une balle qui rebondit sur les murs

Ajoutez une balle avec une position et une vitesse en pixels par trame. Voici
les nouvelles globales, la nouvelle fonction, et les deux lignes qui la raccordent à
`update()` et `draw()` :

```lua
BALL_SIZE    = 10

ball_x  = 315                 -- coin supérieur gauche de la balle
ball_y  = 175
ball_vx = 5                   -- vitesse, en pixels par trame
ball_vy = 2
```

```lua
function update_ball()
    ball_x = ball_x + ball_vx
    ball_y = ball_y + ball_vy

    if ball_y < 0 then
        ball_y  = 0
        ball_vy = -ball_vy
    elseif ball_y > SCREEN_H - BALL_SIZE then
        ball_y  = SCREEN_H - BALL_SIZE
        ball_vy = -ball_vy
    end

    -- pour l'instant, les bords gauche et droit font aussi rebondir
    if ball_x < 0 then
        ball_x  = 0
        ball_vx = -ball_vx
    elseif ball_x > SCREEN_W - BALL_SIZE then
        ball_x  = SCREEN_W - BALL_SIZE
        ball_vx = -ball_vx
    end
end
```

```lua
-- dans update() :
    update_ball()

-- dans draw(), après les raquettes :
    rectfill(ball_x, ball_y, ball_x + BALL_SIZE - 1, ball_y + BALL_SIZE - 1)
```

Remarques :

* La position est le **coin supérieur gauche** de la balle, comme pour les raquettes.
  Tous les calculs de collision ci-dessous utilisent la même convention, et c'est
  ce qui les garde simples.
* La vitesse est ajoutée une fois par trame : 5 pixels par trame font 300 pixels par
  seconde, soit la traversée du terrain en un peu plus de deux secondes. Il n'y a pas de
  pas de temps par lequel la mettre à l'échelle.
* Quand la balle dépasse un bord, nous faisons deux choses : la remettre exactement
  sur le bord, et inverser la composante de vitesse. Inverser sans
  repositionner peut laisser une balle rapide hors du mur pendant une trame, puis
  l'inverser une seconde fois.
* Les nombres sont des flottants 32 bits, donc `ball_x` peut contenir une fraction (ce sera
  le cas plus tard, après multiplication par un cosinus). `rectfill()` arrondit les
  coordonnées à l'entier inférieur, une position fractionnaire ne pose donc pas de problème.

**Vous devriez maintenant voir** un carré blanc rebondir partout sur l'écran
indéfiniment, en passant devant les raquettes, sur les quatre bords.

## Étape 4 : collisions avec les raquettes, angles et accélération

Place à la première vraie logique de jeu. Trois idées : un test de chevauchement de boîtes, une
règle pour l'angle auquel la balle repart, et une vitesse qui augmente.

### Boîtes alignées sur les axes

Une boîte est un bord gauche, un bord supérieur, une largeur et une hauteur. Deux boîtes
se chevauchent exactement quand elles se chevauchent sur les **deux** axes, et deux intervalles
se chevauchent quand chacun commence avant que l'autre ne finisse :

```text
        ax        ax+aw
         |---A----|
              |----B----|
             bx        bx+bw        overlap in x:  ax < bx+bw  and  bx < ax+aw
```

```lua
-- Les boîtes (ax, ay, aw, ah) et (bx, by, bw, bh) se chevauchent-elles ?
function overlap(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and bx < ax + aw
       and ay < by + bh and by < ay + ah
end
```

(Utiliser `<` et non `<=` signifie que des boîtes qui se touchent seulement ne comptent pas.)

### Le rebond

```lua
BALL_SPEED_START = 5          -- pixels par trame
BALL_SPEED_MAX   = 11
SPEED_STEP       = 0.4        -- ajouté à chaque coup de raquette
MAX_BOUNCE       = 0.9        -- radians : environ 52 degrés par rapport à l'horizontale

ball_speed = BALL_SPEED_START
```

```lua
function bounce_off_paddle(player)
    local px = LEFT_X
    local dir = 1                           -- direction dans laquelle la balle repart
    if player == 2 then
        px  = RIGHT_X
        dir = -1
    end

    -- seule une balle qui se dirige vers cette raquette peut la toucher
    if ball_vx * dir > 0 then return end

    if not overlap(ball_x, ball_y, BALL_SIZE, BALL_SIZE,
                   px, paddle_y[player], PADDLE_W, PADDLE_H) then
        return
    end

    -- où a-t-elle touché ?  -1 = bord supérieur de la raquette, +1 = bord inférieur
    local rel = (ball_y + BALL_SIZE / 2) - (paddle_y[player] + PADDLE_H / 2)
    rel = rel / (PADDLE_H / 2 + BALL_SIZE / 2)
    if rel < -1 then rel = -1 end
    if rel >  1 then rel =  1 end

    local angle = rel * MAX_BOUNCE
    ball_speed = math.min(ball_speed + SPEED_STEP, BALL_SPEED_MAX)
    ball_vx = dir * ball_speed * math.cos(angle)
    ball_vy = ball_speed * math.sin(angle)

    -- sortir la balle de la raquette pour qu'elle ne puisse pas la retoucher
    if player == 1 then
        ball_x = LEFT_X + PADDLE_W
    else
        ball_x = RIGHT_X - BALL_SIZE
    end
end
```

Appelez-la depuis `update_ball()`, après les tests des murs :

```lua
    bounce_off_paddle(1)
    bounce_off_paddle(2)
```

Pourquoi c'est écrit ainsi :

* **Seulement à l'approche.** Une raquette ne peut toucher qu'une balle qui
  se dirige vers elle. `ball_vx * dir > 0` signifie « la balle est déjà en train de
  repartir » ; la fonction se termine avant de tester quoi que ce soit. Cela empêche une
  balle qui chevauche encore la raquette pendant une trame de rebondir
  deux fois.
* **L'angle dépend du point d'impact.** `rel` est la distance entre le centre de la balle
  et le centre de la raquette, mise à l'échelle pour que les extrémités de la
  raquette donnent -1 et +1. L'angle de sortie vaut `rel * MAX_BOUNCE` :
  le plein centre donne un renvoi à plat, les bords l'envoient à environ 52
  degrés. C'est la décision la plus importante de Pong pour les sensations de jeu ; c'est
  ce qui permet à un joueur de viser.
* **Vitesse et direction sont séparées.** Nous gardons `ball_speed` comme nombre
  et reconstruisons la vitesse vectorielle à partir de lui : `vx = dir * speed * cos(angle)` et
  `vy = speed * sin(angle)`. La vitesse totale reste constante quel que soit
  l'angle, et l'accélération tient en une ligne (`ball_speed + SPEED_STEP`),
  plafonnée par `math.min`.
* **Le plafond sert à éviter l'effet tunnel.** Une balle qui se déplace en une
  trame de plus que l'épaisseur de ce qu'elle touche peut passer par-dessus. La balle
  et la raquette font chacune 10 pixels d'épaisseur, donc le chevauchement se produit n'importe où dans une
  fenêtre de 20 pixels ; avec une vitesse maximale de 11 pixels par trame, la balle
  ne peut pas la sauter. Si vous montez `BALL_SPEED_MAX` au-delà d'environ 19, il vous faut
  un test plus malin (avancer par petits pas, ou tester la trajectoire).
* **Repousser la balle.** Fixer `ball_x` sur la face de la raquette place
  la balle proprement à l'extérieur, quelle que soit la profondeur qu'elle avait atteinte.
* `math.min`, `math.cos` et `math.sin` sont compilés en dur ; `math.cos` et
  `math.sin` prennent des radians.

**Vous devriez maintenant voir** la balle renvoyée par les deux raquettes, sous des angles
d'autant plus raides qu'elle touche loin du milieu, et de plus en plus rapide à chaque
coup. Elle rebondit encore sur les bords gauche et droit (nous corrigeons cela
ensuite), donc une balle manquée revient simplement.

## Étape 5 : états, service et score

Un vrai jeu, c'est plus qu'une balle : il a un écran titre, une pause avant
chaque service, un moment pour voir le score, et une fin. La façon propre de
gérer cela est une **machine à états** : une variable dit ce que fait le jeu
en ce moment, et chaque état a son propre code de mise à jour.

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Serve: START
    Serve --> Play: après 60 trames
    Play --> Point: la balle sort du terrain
    Point --> Serve: après 60 trames
    Play --> Over: un joueur atteint 7
    Over --> Title: START
```

Les états ne sont que des nombres, avec des noms :

```lua
WIN_SCORE   = 7
SERVE_DELAY = 60          -- trames pendant lesquelles la balle attend au milieu
POINT_DELAY = 60          -- trames pour regarder le score après un point

STATE_TITLE = 0
STATE_SERVE = 1
STATE_PLAY  = 2
STATE_POINT = 3
STATE_OVER  = 4

state   = STATE_TITLE
timer   = 0               -- trames passées dans l'état courant
winner  = 0
score   = { 0, 0 }
serve_dir = 1             -- +1 : service vers la droite, -1 : vers la gauche

function set_state(s)
    state = s
    timer = 0
end
```

`timer` compte les trames depuis le début de l'état. Une pause de deux secondes s'écrit
`if timer >= 120` ; pas besoin d'horloge.

La balle a maintenant une position neutre, et un lancement :

```lua
function reset_ball()
    ball_x     = (SCREEN_W - BALL_SIZE) / 2
    ball_y     = (SCREEN_H - BALL_SIZE) / 2
    ball_vx    = 0
    ball_vy    = 0
    ball_speed = BALL_SPEED_START
end

function launch_ball()
    ball_vx = serve_dir * ball_speed
    ball_vy = math.random(-3, 3)
end
```

`math.random(m, n)` renvoie un entier de `m` à `n` inclus. Dans
`update_ball()`, le rebond temporaire sur les bords est remplacé par le score : quand
la balle est entièrement sortie d'un côté, c'est l'*autre* joueur qui marque le point.

```lua
function award_point(player)
    score[player] = score[player] + 1
    if player == 1 then serve_dir = 1 else serve_dir = -1 end
    if score[player] >= WIN_SCORE then
        winner = player
        set_state(STATE_OVER)
    else
        set_state(STATE_POINT)
    end
end
```

```lua
    -- à la fin de update_ball(), à la place du rebond gauche/droite :
    if ball_x + BALL_SIZE < 0 then
        award_point(2)
    elseif ball_x > SCREEN_W then
        award_point(1)
    end
```

Puis une petite fonction de mise à jour par état, et un répartiteur :

```lua
function new_game()
    score[1] = 0
    score[2] = 0
    paddle_y[1] = (SCREEN_H - PADDLE_H) / 2
    paddle_y[2] = (SCREEN_H - PADDLE_H) / 2
    serve_dir = 1
    if math.random(0, 1) == 0 then serve_dir = -1 end
    reset_ball()
    set_state(STATE_SERVE)
end

function update_title()
    if btnp(4, 0) then                      -- START
        -- le temps de réaction du joueur fait une très bonne graine aléatoire
        math.randomseed(system.frames())
        new_game()
    end
end

function update_serve()
    update_paddles()
    if timer >= SERVE_DELAY then
        launch_ball()
        set_state(STATE_PLAY)
    end
end

function update_play()
    update_paddles()
    update_ball()
end

function update_point()
    update_paddles()
    if timer >= POINT_DELAY then
        reset_ball()
        set_state(STATE_SERVE)
    end
end

function update_over()
    if btnp(4, 0) then set_state(STATE_TITLE) end
end

function update()
    timer = timer + 1
    if state == STATE_TITLE then
        update_title()
    elseif state == STATE_SERVE then
        update_serve()
    elseif state == STATE_PLAY then
        update_play()
    elseif state == STATE_POINT then
        update_point()
    else
        update_over()
    end
end
```

`update_paddles()` est le code des raquettes de l'étape 2 déplacé dans sa propre
fonction, pour que chaque état puisse le réutiliser : les raquettes bougent toujours pendant que la
balle attend, ce qui est bien plus agréable que de les figer. Tant que nous y
sommes, `move_paddle` gagne un paramètre `speed` (l'étape 6 en a besoin) et une
petite fonction `clamp` se charge de la vérification de plage :

```lua
function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function move_paddle(player, dir, speed)
    paddle_y[player] = clamp(paddle_y[player] + dir * speed,
                             0, SCREEN_H - PADDLE_H)
end

function update_paddles()
    move_paddle(1, read_dir(1), PADDLE_SPEED)
    move_paddle(2, read_dir(2), PADDLE_SPEED)
end
```

Quelques détails :

* **`btnp()` contre `btn()`.** `btnp(id, pad)` n'est vrai qu'à la trame où
  un bouton est enfoncé. Pour les menus et les écrans « appuyez sur Start », c'est ce que
  vous voulez ; `btn()` est vrai à chaque trame où le bouton est maintenu, donc un
  appui prolongé sur START ferait défiler plusieurs écrans d'un coup.
* **La graine aléatoire.** `math.random` lit le générateur de nombres aléatoires
  matériel de la console. Ne comptez pas sur lui pour démarrer différemment à
  chaque lancement : initialisez-le avec quelque chose qui varie. Le compteur de trames au
  moment où le joueur appuie sur START varie suffisamment
  (`system.frames()` compte les trames depuis la mise sous tension).
* **Répartition avec `if/elseif`.** Lua n'a pas de `switch`. Une chaîne de
  comparaisons avec des nombres est rapide et parfaitement lisible.

Et le dessin, qui dépend lui aussi de l'état :

```lua
function draw_scores()
    print(260, 16, score[1])
    print(370, 16, score[2])
end

function draw()
    ioports.gpu.clear(0xFF281810)
    draw_court()

    if state == STATE_TITLE then
        print_centered(120, "P O N G")
        print_centered(220, "PRESS START")
        return
    end

    draw_paddles()
    draw_scores()

    if state == STATE_OVER then
        if winner == 1 then
            print_centered(150, "PLAYER 1 WINS")
        else
            print_centered(150, "PLAYER 2 WINS")
        end
        print_centered(200, "PRESS START")
    else
        draw_ball()
    end
end
```

`draw_court()`, `draw_paddles()` et `draw_ball()` sont le code `rectfill()`
des étapes 1 à 3 déplacé dans des fonctions.

* **`print(x, y, value)`** dessine du texte avec la police du BIOS ; notez que **x
  et y viennent en premier**, puis la valeur, qui peut être une chaîne ou un nombre
  (les nombres sont convertis pour vous). Chaque caractère fait 10 pixels de large et
  20 de haut (voir [BIOS text](../asmref.fr.md#texte-du-bios)), ce dont la fonction auxiliaire
  se sert pour centrer une chaîne :

  ```lua
  function print_centered(y, text)
      print((SCREEN_W - #text * 10) / 2, y, text)   -- police du BIOS : 10 px de large
  end
  ```

  `#text` est la longueur de la chaîne.
* **L'ordre de dessin est l'ordre de peinture.** Le terrain est dessiné en premier, la balle en dernier ;
  les dessins ultérieurs recouvrent les précédents.

L'étape 5, une fois assemblée, est un jeu complet à deux joueurs.

**Vous devriez maintenant voir** un écran titre. START (sur la manette 0) lance une
partie : la balle attend une seconde au milieu, puis part. Quand elle
sort par un bord, le score de l'autre joueur augmente, il y a une pause d'une
seconde, et la balle est servie à nouveau vers le joueur qui vient de
perdre le point. À 7 points, le vainqueur est affiché ; START ramène à
l'écran titre.

## Étape 6 : un adversaire contrôlé par l'ordinateur

Avec un seul humain, la raquette de droite a besoin d'un pilote. L'idée derrière une
IA simple est de *jouer comme une personne d'habileté limitée*, pas de calculer
le coup parfait :

```lua
AI_SPEED = 4              -- l'ordinateur est un peu plus lent que vous
players  = 1              -- 1 = contre l'ordinateur, 2 = deux humains

-- L'ordinateur : suivre la balle quand elle vient vers nous, sinon
-- revenir doucement vers le milieu. La zone morte l'empêche de trembloter.
function ai_dir()
    local target = SCREEN_H / 2
    if ball_vx > 0 then target = ball_y + BALL_SIZE / 2 end
    local diff = target - (paddle_y[2] + PADDLE_H / 2)
    if diff > 8 then return 1 end
    if diff < -8 then return -1 end
    return 0
end
```

`ai_dir()` renvoie les mêmes -1, 0 ou +1 que `read_dir()`, donc le
reste du jeu ne fait pas la différence. On peut le battre pour trois
raisons : sa vitesse (4) est inférieure à celle de la raquette (6) ; il suit la
position *actuelle* de la balle, pas l'endroit où elle arrivera ; et une balle très inclinée
(des vitesses proches de 11 sous un angle de 52 degrés donnent une vitesse verticale
d'environ 8 pixels par trame) le distance. Réglez `AI_SPEED` et la zone morte
(8) à votre goût.

`update_paddles()` choisit désormais :

```lua
function update_paddles()
    move_paddle(1, read_dir(1), PADDLE_SPEED)
    if players == 2 then
        move_paddle(2, read_dir(2), PADDLE_SPEED)
    else
        move_paddle(2, ai_dir(), AI_SPEED)
    end
end
```

(`move_paddle` prend déjà une vitesse, l'IA peut donc en utiliser une
autre.)

L'écran titre choisit le mode. Dans `update_title()` :

```lua
    if btnp(2, 0) or btnp(3, 0) then        -- Haut ou Bas : choisir un mode
        players = 3 - players               -- 1 <-> 2
    end
```

`3 - players` transforme 1 en 2 et 2 en 1. Et l'écran titre dessine un
repère à côté du choix courant :

```lua
        print_centered(100, "P O N G")
        if players == 1 then
            print_centered(180, "> 1 PLAYER <")
            print_centered(210, "  2 PLAYERS  ")
        else
            print_centered(180, "  1 PLAYER  ")
            print_centered(210, "> 2 PLAYERS <")
        end
        print_centered(280, "UP/DOWN: MODE     START: PLAY")
```

Enfin, le texte de fin de partie peut dire qui a gagné :

```lua
        if winner == 1 then
            print_centered(150, "PLAYER 1 WINS")
        elseif players == 1 then
            print_centered(150, "THE COMPUTER WINS")
        else
            print_centered(150, "PLAYER 2 WINS")
        end
```

**Vous devriez maintenant voir** un menu de mode sur l'écran titre. En mode
un joueur, la raquette de droite bouge toute seule.

> [!NOTE]
> Une extension élégante consiste à détecter une deuxième manette au lieu de demander :
> sélectionnez-la avec `ioports.inp.gamepad = 1` et lisez `ioports.inp.status`,
> qui est vrai quand cette manette est connectée. Ce chapitre utilise un menu
> explicite car il fonctionne aussi quand vous testez avec une seule manette.

## Étape 7 : effets sonores

Le son a besoin de fichiers. Les trois effets sont générés par un court script
qui n'utilise que la bibliothèque standard de Python, `make_assets.py` :

```python
RATE = 44100

def tone(freq_start, freq_end, seconds, volume=0.45, square=True):
    """A short beep whose pitch slides from freq_start to freq_end and
    whose volume fades out linearly.  Returns a list of float samples."""
    n = int(RATE * seconds)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / n
        freq = freq_start + (freq_end - freq_start) * t
        phase += freq / RATE
        s = math.sin(2 * math.pi * phase)
        if square:
            s = 1.0 if s >= 0 else -1.0
        out.append(s * volume * (1.0 - t))
    return out

def write_wav(name, samples):
    ...
    with wave.open(path, "wb") as w:
        w.setnchannels(2)          # stéréo
        w.setsampwidth(2)          # 16 bits
        w.setframerate(RATE)       # 44100 Hz
        ...
```

(Le script complet est
[`examples/pong/make_assets.py`](examples/pong/make_assets.py) ; les trois
fichiers générés sont déjà versionnés dans `examples/pong/assets/`.) La
partie importante est le format : l'outil Vircon32 `wav2vircon` attend du
**WAV stéréo 16 bits à 44100 Hz**, le script écrit donc exactement cela,
avec le même échantillon sur les deux canaux. Plus de détails sur la préparation du son dans
[09-sound.md](09-sound.fr.md).

Dans le source Lua, chaque son est déclaré par une indication et reçoit un nom
global contenant son numéro :

```lua
--#sound SND_PADDLE "assets/paddle.wav"
--#sound SND_WALL   "assets/wall.wav"
--#sound SND_SCORE  "assets/score.wav"
```

et se joue avec `sfx.play(sound)`. Ajoutez un appel à chaque événement :

```lua
    -- dans bounce_off_paddle(), après avoir repoussé la balle :
    sfx.play(SND_PADDLE)

    -- dans award_point(), première ligne après le changement de score :
    sfx.play(SND_SCORE)

    -- dans update_ball(), dans les deux branches des murs :
    sfx.play(SND_WALL)
```

`sfx.play()` choisit pour vous le suivant des 15 canaux d'effets (1 à 15),
si bien que des effets qui se chevauchent jouent ensemble et ne coupent jamais la musique, qui
vit sur le canal 0. Un effet sonore ne boucle jamais. (`music.play(snd, ch,
true)` sert aux sons en boucle ; nous l'utilisons dans le scroller.)

**Vous devriez maintenant voir**, et entendre, un court bip aigu quand la raquette frappe, un
bip plus grave quand la balle rebondit sur un mur, et un son descendant quand un point est marqué.

## Étape 8 : un peu de ménage, ou ce que coûte un score

Le programme est complet et correct, mais il y a une chose qui mérite
d'être connue. Par défaut, le tas de v32lua est un *allocateur à pointeur incrémental sans
ramasse-miettes* : chaque chaîne ou table que vous créez reste jusqu'à la
réinitialisation de la console. Regardez le dessin du score :

```lua
    print(260, 16, score[1])
```

Cette ligne est sûre. `print()` transforme un nombre en texte dans un petit tampon
qu'il réutilise, donc rien n'est ajouté au tas, quelle que soit la durée de la
partie. La variante tentante est celle qui fuit :

```lua
    print(260, 16, "P1 " .. score[1])     -- une nouvelle chaîne à chaque trame
```

Chaque `..` crée une nouvelle chaîne, un mot par caractère plus un, et à 60
trames par seconde les anciennes s'accumulent jusqu'à ce que l'écran rouge « out of memory »
apparaisse. Les littéraux chaînes que nous affichons ailleurs (`"PRESS START"`) vivent dans
la ROM de la cartouche et ne coûtent rien.

Ce que coûte `print(number)`, c'est du temps : la conversion s'exécute à chaque trame. Un
score de Pong n'a qu'un chiffre ; nous pouvons donc nous en passer et afficher un littéral qui
existe déjà, environ 135 cycles CPU au lieu de 225. C'est une
goutte d'eau dans un budget de 250 000, mais l'idée, *consulter plutôt que fabriquer*,
vaut d'être vue une fois. Une table des chaînes de chiffres suffit :

```lua
-- Les chiffres du score sous forme de littéraux chaînes : ils vivent en ROM, donc les afficher
-- n'alloue rien (voir « un peu de ménage » dans le tutoriel).
DIGITS = { [0] = "0", "1", "2", "3", "4", "5", "6", "7", "8", "9" }
```

```lua
function draw_scores()
    print(260, 16, DIGITS[score[1]])
    print(370, 16, DIGITS[score[2]])
end
```

Rien n'est alloué par trame, ni ici ni ailleurs dans le jeu. C'est
la principale habitude à emporter de ce chapitre vers les deux suivants : **sur un tas sans ramasse-miettes, faites vos allocations
une fois, au démarrage, et gardez le chemin de chaque trame libre de `..`,
`tostring()`, `{}` et de fermetures.** Snake montre la même idée avec des
tables, et [13-memory-and-arenas.md](13-memory-and-arenas.fr.md) couvre
tout le modèle mémoire et les deux modes qui libèrent de la mémoire, `--gc arena`
et le ramasse-miettes de `--gc marksweep`.

## Le listing complet

<details>
<summary>examples/pong/pong.lua (version finale, 339 lignes)</summary>

```lua
--#title "Pong"
--#version "1.0"
--#sound SND_PADDLE "assets/paddle.wav"
--#sound SND_WALL   "assets/wall.wav"
--#sound SND_SCORE  "assets/score.wav"

-- Pong pour Vircon32, écrit avec v32lua (API native).
-- La manette 0 contrôle la raquette de gauche, la manette 1 celle de droite.
-- Haut/Bas pour bouger, START lance une partie.

------------------------------------------------------------------------
-- Constantes
------------------------------------------------------------------------
SCREEN_W = 640
SCREEN_H = 360

PADDLE_W     = 10
PADDLE_H     = 64
PADDLE_SPEED = 6
AI_SPEED     = 4          -- l'ordinateur est un peu plus lent que vous
MARGIN       = 24
LEFT_X       = MARGIN
RIGHT_X      = SCREEN_W - MARGIN - PADDLE_W

BALL_SIZE        = 10
BALL_SPEED_START = 5      -- pixels par trame
BALL_SPEED_MAX   = 11
SPEED_STEP       = 0.4    -- ajouté à chaque coup de raquette
MAX_BOUNCE       = 0.9    -- radians : environ 52 degrés par rapport à l'horizontale

WIN_SCORE   = 7
SERVE_DELAY = 60          -- trames pendant lesquelles la balle attend au milieu
POINT_DELAY = 60          -- trames pour regarder le score après un point

STATE_TITLE = 0
STATE_SERVE = 1
STATE_PLAY  = 2
STATE_POINT = 3
STATE_OVER  = 4

-- Les chiffres du score sous forme de littéraux chaînes : ils vivent en ROM, donc les afficher
-- n'alloue rien (voir « un peu de ménage » dans le tutoriel).
DIGITS = { [0] = "0", "1", "2", "3", "4", "5", "6", "7", "8", "9" }

------------------------------------------------------------------------
-- État du jeu
------------------------------------------------------------------------
state   = STATE_TITLE
timer   = 0               -- trames passées dans l'état courant
players = 1               -- 1 = contre l'ordinateur, 2 = deux humains
winner  = 0

paddle_y = { 148, 148 }   -- bord supérieur de chaque raquette (indice = joueur)
score    = { 0, 0 }

ball_x     = 315          -- coin supérieur gauche de la balle
ball_y     = 175
ball_vx    = 0            -- vitesse en pixels par trame
ball_vy    = 0
ball_speed = BALL_SPEED_START
serve_dir  = 1            -- +1 : service vers la droite, -1 : vers la gauche

------------------------------------------------------------------------
-- Fonctions auxiliaires
------------------------------------------------------------------------
function set_state(s)
    state = s
    timer = 0
end

function print_centered(y, text)
    print((SCREEN_W - #text * 10) / 2, y, text)   -- police du BIOS : 10 px de large
end

-- Les boîtes (ax, ay, aw, ah) et (bx, by, bw, bh) se chevauchent-elles ?
function overlap(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and bx < ax + aw
       and ay < by + bh and by < ay + ah
end

function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

------------------------------------------------------------------------
-- Raquettes
------------------------------------------------------------------------
function move_paddle(player, dir, speed)
    paddle_y[player] = clamp(paddle_y[player] + dir * speed,
                             0, SCREEN_H - PADDLE_H)
end

-- Haut/Bas sur la manette de ce joueur : -1, 0 ou +1
function read_dir(player)
    local pad = player - 1                  -- joueur 1 -> manette 0
    local dir = 0
    if btn(2, pad) then dir = dir - 1 end   -- Haut
    if btn(3, pad) then dir = dir + 1 end   -- Bas
    return dir
end

-- L'ordinateur : suivre la balle quand elle vient vers nous, sinon
-- revenir doucement vers le milieu. La zone morte l'empêche de trembloter.
function ai_dir()
    local target = SCREEN_H / 2
    if ball_vx > 0 then target = ball_y + BALL_SIZE / 2 end
    local diff = target - (paddle_y[2] + PADDLE_H / 2)
    if diff > 8 then return 1 end
    if diff < -8 then return -1 end
    return 0
end

function update_paddles()
    move_paddle(1, read_dir(1), PADDLE_SPEED)
    if players == 2 then
        move_paddle(2, read_dir(2), PADDLE_SPEED)
    else
        move_paddle(2, ai_dir(), AI_SPEED)
    end
end

------------------------------------------------------------------------
-- Balle
------------------------------------------------------------------------
function reset_ball()
    ball_x     = (SCREEN_W - BALL_SIZE) / 2
    ball_y     = (SCREEN_H - BALL_SIZE) / 2
    ball_vx    = 0
    ball_vy    = 0
    ball_speed = BALL_SPEED_START
end

function launch_ball()
    ball_vx = serve_dir * ball_speed
    ball_vy = math.random(-3, 3)
end

function bounce_off_paddle(player)
    local px = LEFT_X
    local dir = 1                           -- direction dans laquelle la balle repart
    if player == 2 then
        px  = RIGHT_X
        dir = -1
    end

    -- seule une balle qui se dirige vers cette raquette peut la toucher
    if ball_vx * dir > 0 then return end

    if not overlap(ball_x, ball_y, BALL_SIZE, BALL_SIZE,
                   px, paddle_y[player], PADDLE_W, PADDLE_H) then
        return
    end

    -- où a-t-elle touché ?  -1 = bord supérieur de la raquette, +1 = bord inférieur
    local rel = (ball_y + BALL_SIZE / 2) - (paddle_y[player] + PADDLE_H / 2)
    rel = clamp(rel / (PADDLE_H / 2 + BALL_SIZE / 2), -1, 1)

    local angle = rel * MAX_BOUNCE
    ball_speed = math.min(ball_speed + SPEED_STEP, BALL_SPEED_MAX)
    ball_vx = dir * ball_speed * math.cos(angle)
    ball_vy = ball_speed * math.sin(angle)

    -- sortir la balle de la raquette pour qu'elle ne puisse pas la retoucher
    if player == 1 then
        ball_x = LEFT_X + PADDLE_W
    else
        ball_x = RIGHT_X - BALL_SIZE
    end
    sfx.play(SND_PADDLE)
end

function award_point(player)
    score[player] = score[player] + 1
    sfx.play(SND_SCORE)
    if player == 1 then serve_dir = 1 else serve_dir = -1 end
    if score[player] >= WIN_SCORE then
        winner = player
        set_state(STATE_OVER)
    else
        set_state(STATE_POINT)
    end
end

function update_ball()
    ball_x = ball_x + ball_vx
    ball_y = ball_y + ball_vy

    if ball_y < 0 then
        ball_y  = 0
        ball_vy = -ball_vy
        sfx.play(SND_WALL)
    elseif ball_y > SCREEN_H - BALL_SIZE then
        ball_y  = SCREEN_H - BALL_SIZE
        ball_vy = -ball_vy
        sfx.play(SND_WALL)
    end

    bounce_off_paddle(1)
    bounce_off_paddle(2)

    -- entièrement sortie par le bord gauche ou droit : l'autre joueur marque
    if ball_x + BALL_SIZE < 0 then
        award_point(2)
    elseif ball_x > SCREEN_W then
        award_point(1)
    end
end

------------------------------------------------------------------------
-- Une fonction de mise à jour par état
------------------------------------------------------------------------
function new_game()
    score[1] = 0
    score[2] = 0
    paddle_y[1] = (SCREEN_H - PADDLE_H) / 2
    paddle_y[2] = (SCREEN_H - PADDLE_H) / 2
    serve_dir = 1
    if math.random(0, 1) == 0 then serve_dir = -1 end
    reset_ball()
    set_state(STATE_SERVE)
end

function update_title()
    if btnp(2, 0) or btnp(3, 0) then        -- Haut ou Bas : choisir un mode
        players = 3 - players               -- 1 <-> 2
    end
    if btnp(4, 0) then                      -- START
        -- le temps de réaction du joueur fait une très bonne graine aléatoire
        math.randomseed(system.frames())
        new_game()
    end
end

function update_serve()
    update_paddles()
    if timer >= SERVE_DELAY then
        launch_ball()
        set_state(STATE_PLAY)
    end
end

function update_play()
    update_paddles()
    update_ball()
end

function update_point()
    update_paddles()
    if timer >= POINT_DELAY then
        reset_ball()
        set_state(STATE_SERVE)
    end
end

function update_over()
    if btnp(4, 0) then set_state(STATE_TITLE) end
end

function update()
    timer = timer + 1
    if state == STATE_TITLE then
        update_title()
    elseif state == STATE_SERVE then
        update_serve()
    elseif state == STATE_PLAY then
        update_play()
    elseif state == STATE_POINT then
        update_point()
    else
        update_over()
    end
end

------------------------------------------------------------------------
-- Dessin
------------------------------------------------------------------------
function draw_court()
    for y = 0, SCREEN_H - 1, 24 do
        rectfill(318, y, 321, y + 11, 0xFF606060)
    end
end

function draw_paddles()
    rectfill(LEFT_X,  paddle_y[1], LEFT_X  + PADDLE_W - 1, paddle_y[1] + PADDLE_H - 1)
    rectfill(RIGHT_X, paddle_y[2], RIGHT_X + PADDLE_W - 1, paddle_y[2] + PADDLE_H - 1)
end

function draw_ball()
    rectfill(ball_x, ball_y, ball_x + BALL_SIZE - 1, ball_y + BALL_SIZE - 1)
end

function draw_scores()
    print(260, 16, DIGITS[score[1]])
    print(370, 16, DIGITS[score[2]])
end

function draw()
    ioports.gpu.clear(0xFF281810)
    draw_court()

    if state == STATE_TITLE then
        print_centered(100, "P O N G")
        if players == 1 then
            print_centered(180, "> 1 PLAYER <")
            print_centered(210, "  2 PLAYERS  ")
        else
            print_centered(180, "  1 PLAYER  ")
            print_centered(210, "> 2 PLAYERS <")
        end
        print_centered(280, "UP/DOWN: MODE     START: PLAY")
        return
    end

    draw_paddles()
    draw_scores()

    if state == STATE_OVER then
        if winner == 1 then
            print_centered(150, "PLAYER 1 WINS")
        elseif players == 1 then
            print_centered(150, "THE COMPUTER WINS")
        else
            print_centered(150, "PLAYER 2 WINS")
        end
        print_centered(200, "PRESS START")
    else
        draw_ball()
    end
end

------------------------------------------------------------------------
-- Point d'entrée : appelé une fois par trame, suivi d'un WAIT automatique
------------------------------------------------------------------------
function game_loop()
    update()
    draw()
end
```

</details>

## Compilez-le

Depuis `examples/pong/`, avec les DevTools de Vircon32 (`assemble`,
`packrom`, `wav2vircon`) et `v32lua` dans votre `PATH` (voir
[02-installing.md](02-installing.fr.md)) :

```sh
python3 make_assets.py       # facultatif : les WAV sont déjà là
v32lua -o obj/pong.asm pong.lua
./Make.sh                    # sous Windows : Make.bat
```

Le premier lancement de `v32lua` écrit `obj/pong.asm`, `obj/pong.xml` et les deux
scripts de compilation `Make.sh` et `Make.bat` à côté de `pong.lua`. (Le compilateur
crée `obj/` s'il n'existe pas, et le script crée `bin/`.) `Make.sh` refait la compilation, puis
assemble avec `assemble`, convertit chaque son avec `wav2vircon`, et
empaquette avec `packrom` dans `bin/pong.v32` ; si `v32opt` est installé, il
compile aussi une version optimisée `bin/pongOpt.v32`. Chargez `bin/pong.v32` dans
l'émulateur Vircon32 ou dans [v32sim](https://github.com/wedge1020/v32sim).
Les éléments de cette chaîne sont expliqués dans
[04-build-pipeline.md](04-build-pipeline.fr.md).

Aucun des fichiers générés (`.asm`, `.xml`, `.vsnd`, `.vbin`, `.v32`,
`Make.sh`, `Make.bat`) n'est conservé dans le dépôt ; voir
`examples/.gitignore`. Tout ce que produit la compilation se trouve dans `obj/` et
`bin/`, donc `rm -rf bin obj` fait le ménage.

## Idées pour aller plus loin

* **Des murs visibles et un terrain plus joli.** Dessinez une fine barre en haut et
  en bas, et une bordure.
* **Des chiffres plus grands.** Dessinez les scores avec des segments `rectfill()` ou avec
  une texture de chiffres (Snake montre comment construire une planche de sprites).
* **De l'effet.** Laissez le mouvement propre de la raquette s'ajouter au `ball_vy` de la balle
  au moment de la frappe.
* **Une pause.** Ajoutez un `STATE_PAUSE` dans lequel on entre avec `btnp(4)` pendant le jeu ;
  le diagramme mermaid montre combien cela coûte peu.
* **Des niveaux de difficulté.** Faites de `AI_SPEED`, de la zone morte et de la réaction
  de l'IA (ne suivre la balle qu'une fois la ligne médiane franchie) un choix de menu.
* **Détecter automatiquement le second joueur** avec `ioports.inp.status` (voir la
  remarque de l'étape 6).
* **Une variante à deux balles**, avec deux jeux de variables `ball_*`, ou une
  table par balle. Mesurez ce que cela coûte avec `system.cycles()`.
* **Des services variés.** Rendez aléatoire la hauteur du service, ou laissez le serveur viser
  avec Haut/Bas avant d'appuyer sur A.

---

← [9. Le son](09-sound.fr.md) · [Index](README.fr.md) · [11. Tutoriel : Snake](11-tutorial-snake.fr.md) →
