[English](11-tutorial-snake.md) | [Español](11-tutorial-snake.es.md) | **Français**

# Tutoriel : Snake

Snake est l'exercice classique de *logique de grille* : tout se passe sur une
grille de cases, le monde avance par pas discrets, et la structure de données
intéressante est le serpent lui-même, une file qui grandit à un bout et
rétrécit à l'autre. Dans ce chapitre, vous le construisez en huit étapes, avec
une petite planche de sprites, un tampon circulaire, une entrée mise en tampon, et la carte mémoire
pour un meilleur score qui survit à une extinction de la console. En chemin, nous examinons de près
une chose que tout programmeur Lua sur Vircon32 doit connaître :
**l'allocation sur un tas sans ramasse-miettes.**

Le jeu terminé est
[`examples/snake/snake.lua`](examples/snake/snake.lua). Si vous n'avez pas
fait [Pong](10-tutorial-pong.fr.md), lisez d'abord sa première section sur le modèle
de trame ; ce chapitre suppose connus `game_loop()` et `rectfill()`.

> [!NOTE]
> Tout ce qui suit a été vérifié en compilant avec v32lua `20270101-release`.

## Sommaire

- [Conception : la grille, l'anneau et l'horloge](#conception--la-grille-lanneau-et-lhorloge)
- [Étape 1 : une planche de sprites et ses régions](#étape-1--une-planche-de-sprites-et-ses-régions)
- [Étape 2 : le serpent comme tampon circulaire](#étape-2--le-serpent-comme-tampon-circulaire)
- [Étape 3 : se déplacer à pas fixe](#étape-3--se-déplacer-à-pas-fixe)
- [Étape 4 : se diriger, avec un tampon de virages](#étape-4--se-diriger-avec-un-tampon-de-virages)
- [Étape 5 : nourriture, croissance et collisions](#étape-5--nourriture-croissance-et-collisions)
- [Étape 6 : les états et la fin de partie](#étape-6--les-états-et-la-fin-de-partie)
- [Étape 7 : score, vitesse et la question de l'allocation](#étape-7--score-vitesse-et-la-question-de-lallocation)
- [Étape 8 : un meilleur score sur la carte mémoire](#étape-8--un-meilleur-score-sur-la-carte-mémoire)
- [Le listing complet](#le-listing-complet)
- [Compilez-le](#compilez-le)
- [Idées pour aller plus loin](#idées-pour-aller-plus-loin)

## Conception : la grille, l'anneau et l'horloge

**La grille.** L'écran fait 640 sur 360 pixels. Avec des cases de 20 pixels, cela
donne 32 colonnes, et 17 lignes sous une bande de 20 pixels en haut pour le
score (la police du BIOS fait 20 pixels de haut). Une position dans le jeu est une
paire de petits entiers `(x, y)` avec `x` dans 0..31 et `y` dans 0..16 ; elle ne
devient des pixels qu'au moment du dessin : `x * 20`, `20 + y * 20`.

**L'anneau.** Le serpent est une liste de cases de la queue à la tête. Chaque déplacement
ajoute une case à la tête et, sauf si le serpent vient de manger, en retire une à
la queue. C'est une *file*. Une table utilisée comme file a un problème
classique : si vous retirez par l'avant avec `table.remove(t, 1)`, chaque
élément est décalé vers le bas ; si vous insérez à l'avant, de même. Un **tampon
circulaire** évite de déplacer quoi que ce soit : gardez un tableau de taille fixe, un indice pour
la tête et un indice pour la queue, et laissez les deux indices faire le tour de la
fin du tableau :

```text
  slot:   1   2   3   4   5   6   7   8        CAP = 8 (in the game: 544)
        +---+---+---+---+---+---+---+---+
        | . | T | o | o | H | . | . | . |      T = tail, H = head, o = body
        +---+---+---+---+---+---+---+---+
              ^               ^
            tail=2          head=5

  next slot after i:  i % CAP + 1      (8 -> 1, so the ring wraps)
```

Déplacer le serpent d'une case revient à : avancer `head` (y écrire la nouvelle
position) et avancer `tail`. Aucune table n'est créée ni redimensionnée. Le
tableau est dimensionné pour le pire cas : un serpent qui remplit tout le plateau,
`32 * 17 = 544` cases.

**L'horloge.** Le jeu tourne 60 fois par seconde, mais le serpent devrait
avancer de 6 à 15 cases par seconde environ. La solution est un *pas fixe* :
comptez les trames, et n'exécutez la logique de déplacement que toutes les N trames. L'entrée
et le dessin ont toujours lieu à chaque trame.

```mermaid
flowchart LR
    A["game_loop : à chaque trame"] --> B["lire l'entrée (à chaque trame)"]
    B --> C{"step_timer a atteint N ?"}
    C -- "non" --> E["dessiner"]
    C -- "oui" --> D["move_snake (toutes les N trames)"]
    D --> E
```

## Étape 1 : une planche de sprites et ses régions

Pong dessinait tout avec des rectangles. Snake utilise des images. Une cartouche
Vircon32 contient jusqu'à 256 textures, chacune d'au plus 1024 sur 1024 pixels ; le
GPU dessine des **régions** (des rectangles) découpées dans la texture actuellement
sélectionnée. Notre planche est minuscule : sept tuiles de 20 pixels en ligne, 140 sur 20
pixels.

La planche est produite par un script, `make_assets.py`, qui utilise Pillow (à installer
avec `pip install pillow`). Il dessine une tuile de corps, une tuile de nourriture, une tête
tournée vers la droite, et fait pivoter la tête pour les trois autres directions :

```python
tiles = [body(), food()]
h = head_right()
# Pillow tourne dans le sens antihoraire ; « bas » est 90 degrés dans le sens horaire.
tiles += [h, h.rotate(-90), h.rotate(180), h.rotate(90)]
tiles.append(head_right(dead=True))

sheet = Image.new("RGBA", (TILE * len(tiles), TILE), (0, 0, 0, 0))
for i, t in enumerate(tiles):
    sheet.paste(t, (i * TILE, 0))
```

(Le script complet est
[`examples/snake/make_assets.py`](examples/snake/make_assets.py), et
`examples/snake/assets/snake.png` est versionné : vous n'avez donc besoin de le lancer
que pour changer les graphismes.) Les tuiles de tête sont rangées dans l'ordre *droite,
bas, gauche, haut*, ce qui nous permettra de choisir la bonne avec
`TILE_HEAD + dir`.

Passons à son utilisation. Une texture se déclare avec une indication, qui vous donne une
variable globale contenant son numéro ; les régions se définissent avec les ports du GPU. Voici un
programme complet qui affiche chaque tuile :

```lua
--#title "Snake"
--#texture SHEET "assets/snake.png"

CELL      = 20                    -- une case de la grille fait 20 x 20 pixels
NUM_TILES = 7

function init()
    ioports.gpu.texture = SHEET
    for i = 0, NUM_TILES - 1 do
        ioports.gpu.region = i
        ioports.gpu.minX = i * CELL
        ioports.gpu.minY = 0
        ioports.gpu.maxX = i * CELL + CELL - 1
        ioports.gpu.maxY = CELL - 1
        ioports.gpu.hotX = i * CELL            -- point d'ancrage = coin supérieur gauche
        ioports.gpu.hotY = 0
    end
end

function game_loop()
    ioports.gpu.clear(0xFF281818)
    for i = 0, NUM_TILES - 1 do
        spr(i, 40 + i * 30, 100)
    end
end
```

* `--#texture SHEET "assets/snake.png"` ajoute le PNG à la cartouche
  et fait contenir à la variable globale `SHEET` son numéro de texture (0 ici, puisque c'est
  la première). La compilation convertit le PNG pour vous.
* **`init()`** s'exécute une fois, avant le premier `game_loop()`. C'est
  l'endroit où définir les régions, car les régions sont un état du GPU qui persiste.
* **Une région** se sélectionne par son numéro (`ioports.gpu.region`), puis
  se décrit en écrivant ses coins (`minX`, `minY`, `maxX`, `maxY`, tous
  inclusifs et en pixels de texture) et son **point d'ancrage** (`hotX`, `hotY`),
  le point de la région qui est placé à la position de dessin.
  Placer le point d'ancrage au coin supérieur gauche signifie que `spr(i, x, y)` place
  le coin supérieur gauche de la tuile en `(x, y)`. (Écrire `minX`/`minY` règle aussi le
  point d'ancrage sur les mêmes valeurs, mais l'écrire explicitement est plus clair, et vous
  devez régler le point d'ancrage *après* le minimum si vous voulez autre chose.)
* **Une boucle définit les sept régions.** Comme les tuiles forment une ligne
  régulière, la région `i` est simplement le rectangle qui commence à `i * 20`. Les numéros de région
  sont alors des numéros de tuile, ce qui garde le code simple.
  [07-graphics.md](07-graphics.fr.md) traite les régions en profondeur.
* `spr(region, x, y)` dessine une région à une position en pixels.

**Vous devriez maintenant voir** sept tuiles en ligne sur un fond sombre : un
segment de corps vert, une pomme rouge, quatre têtes vertes regardant à droite, en bas,
à gauche et en haut, et une tête aux yeux barrés d'une croix.

## Étape 2 : le serpent comme tampon circulaire

Passons au modèle de données. Nouvelles variables globales (montrées avec leurs voisines de
l'étape 1 ; `init()` définit aussi les régions, comme avant) :

```lua
GRID_W  = 32                      -- 32 colonnes ...
GRID_H  = 17                      -- ... et 17 lignes sous un HUD de 20 px
FIELD_Y = 20                      -- y à l'écran du haut de la grille
CAP     = GRID_W * GRID_H         -- le plus de cases que le serpent pourrait jamais remplir

DIR_RIGHT = 0
DIR_DOWN  = 1
DIR_LEFT  = 2
DIR_UP    = 3

TILE_BODY = 0
TILE_FOOD = 1
TILE_HEAD = 2                     -- 2..5 : droite, bas, gauche, haut
TILE_DEAD = 6

body_x = {}                       -- tampon circulaire : x de chaque case du corps
body_y = {}                       -- tampon circulaire : y de chaque case du corps
head   = 1                        -- indice de la tête dans l'anneau
tail   = 1                        -- indice de la queue dans l'anneau
len    = 0
dir    = DIR_RIGHT
```

Deux tableaux parallèles, `body_x` et `body_y`, plutôt qu'une table d'enregistrements
`{x=..., y=...}`. C'est un choix délibéré, et sa raison est
au cœur de ce chapitre : des enregistrements obligeraient à créer une table pour
chaque case que le serpent visite (voir l'étape 7). Des tableaux parallèles de simples
nombres n'ont besoin de rien d'autre que des deux tableaux.

Les directions sont des nombres de 0 à 3, *dans le sens horaire en partant de la droite*. Cet ordre
rend deux choses peu coûteuses : le sprite de la tête est `TILE_HEAD + dir`,
et la direction opposée est `(d + 2) % 4`.

Remplissez les tableaux une fois, dans `init()`, et mettez en place un serpent de départ :

```lua
    -- dans init(), après les régions : tout allouer une seule fois
    for i = 1, CAP do
        body_x[i] = 0
        body_y[i] = 0
    end

    new_game()
```

```lua
function new_game()
    -- un serpent de 3 cases au milieu du terrain, vers la droite
    local y = math.floor(GRID_H / 2)
    for n = 1, 3 do
        body_x[n] = 8 + n
        body_y[n] = y
    end
    tail = 1
    head = 3
    len  = 3
    dir  = DIR_RIGHT
end
```

`math.floor` arrondit vers le bas ; `GRID_H / 2` vaut 8,5 parce que `/` est une division
flottante. Le serpent occupe les emplacements 1 à 3, la queue en premier.

Pour dessiner, parcourez l'anneau à partir de la queue, et dessinez la tête à part pour qu'elle
ait sa propre image :

```lua
function draw_tile(tile, x, y)
    spr(tile, x * CELL, FIELD_Y + y * CELL)
end

function draw_snake()
    local i = tail
    for n = 1, len - 1 do
        draw_tile(TILE_BODY, body_x[i], body_y[i])
        i = i % CAP + 1
    end
    draw_tile(TILE_HEAD + dir, body_x[head], body_y[head])
end

function game_loop()
    ioports.gpu.clear(0xFF281818)
    rect(0, FIELD_Y - 1, SCREEN_W - 1, SCREEN_H - 1, 0xFF886644)
    draw_snake()
end
```

`rect(x1, y1, x2, y2, color)` dessine un contour de 1 pixel ; nous l'utilisons comme
bordure du terrain de jeu.

**Vous devriez maintenant voir** un serpent de trois segments, tourné vers la droite, dans un terrain
encadré. Il ne bouge pas encore.

## Étape 3 : se déplacer à pas fixe

Déplacer le serpent, c'est le tampon circulaire à l'œuvre :

```lua
DX = { [0] =  1, 0, -1,  0 }
DY = { [0] =  0, 1,  0, -1 }

START_STEP = 10                   -- trames entre deux déplacements
```

`DX` et `DY` sont des tables de correspondance d'un numéro de direction vers un pas. La
syntaxe du constructeur `{ [0] = 1, 0, -1, 0 }` place 1 à la clé 0 puis
0, -1, 0 aux clés 1, 2, 3 ; ainsi `DX[DIR_RIGHT]` vaut 1, `DX[DIR_LEFT]` vaut -1.
Une consultation de table remplace un `if` à quatre branches.

```lua
-- Un pas de jeu : avancer la tête d'une case et la queue juste derrière.
function move_snake()
    local nx = body_x[head] + DX[dir]
    local ny = body_y[head] + DY[dir]
    if nx < 0 or nx >= GRID_W or ny < 0 or ny >= GRID_H then
        new_game()                                        -- un mur touché : on recommence
        return
    end

    tail = tail % CAP + 1
    head = head % CAP + 1
    body_x[head] = nx
    body_y[head] = ny
end

function update()
    step_timer = step_timer + 1
    if step_timer >= START_STEP then
        step_timer = 0
        move_snake()
    end
end
```

(avec une variable globale `step_timer = 0`, remise à zéro dans `new_game()`, et un appel à
`update()` en haut de `game_loop()`.) La nouvelle tête est écrite dans
l'emplacement qui suit l'ancienne tête, et la queue avance d'un cran : le serpent
glisse, et rien n'est alloué, copié ni décalé. Pour l'instant, toucher un
mur relance simplement la partie.

À 60 trames par seconde et un pas de 10 trames, le serpent avance de 6
cases par seconde. Le prix de ce schéma est un mouvement visiblement
saccadé à basse vitesse, ce qui est exactement la sensation propre au genre. Une variante fluide
dessinerait la tête à mi-chemin entre deux cases à l'aide de
`step_timer`, une extension facile.

**Vous devriez maintenant voir** le serpent ramper vers la droite, une case à la
fois, jusqu'à ce qu'il touche le mur et que la partie recommence.

## Étape 4 : se diriger, avec un tampon de virages

Le code d'entrée évident ressemble à ceci :

```lua
-- tentant, et subtilement faux
if btn(2) and dir ~= DIR_DOWN then dir = DIR_UP end
```

et il a deux bogues, tous deux dus à l'écart entre l'entrée (60 fois par
seconde) et le déplacement (6 fois par seconde) :

* Le joueur va vers la droite et appuie sur Haut, puis Gauche, rapidement, *pendant
  un seul pas*. Si chaque appui est comparé à la direction du *dernier
  déplacement* (droite), Haut est accepté et Gauche est rejeté comme demi-tour : le
  second appui est perdu. Si, au contraire, chaque appui est comparé à la direction
  *demandée la plus récente* et appliqué aussitôt, Haut est accepté, puis
  Gauche est accepté (il n'est pas opposé à Haut), et le déplacement suivant va
  à gauche, droit à travers le cou : le serpent fait demi-tour sur lui-même.
* Même sans demi-tour, un appui fait entre deux pas est tout simplement perdu si
  vous ne regardez les boutons qu'au moment où le serpent bouge.

Le remède est de lire les boutons à chaque trame, et de garder une petite **file de
virages en attente**. Chaque nouveau virage est validé par rapport à la direction que le
serpent *aura* au moment d'atteindre ce virage (la dernière direction
mise en file, ou la direction actuelle si la file est vide), et chaque pas
consomme un virage au début de la file.

```mermaid
sequenceDiagram
    participant P as Joueur
    participant Q as file de virages
    participant S as serpent (bouge toutes les 10 trames)
    Note over S: vers la droite
    P->>Q: Haut (valide par rapport à : droite)
    P->>Q: Gauche (valide par rapport à : haut)
    S->>Q: le pas suivant prend Haut
    Note over S: vers le haut
    S->>Q: le pas suivant prend Gauche
    Note over S: vers la gauche, sans demi-tour
```

```lua
-- id de bouton de la manette (0 Gauche, 1 Droite, 2 Haut, 3 Bas) -> direction
BTN_DIR = { [0] = DIR_LEFT, DIR_RIGHT, DIR_UP, DIR_DOWN }

turn_q = { 0, 0 }                 -- virages en tampon (deux au plus)
turn_n = 0

-- Essayer de mettre un virage en file.  Chaque virage est comparé à la direction
-- que le serpent AURA quand il y arrivera : le dernier virage en file, ou la
-- direction actuelle si rien n'est en file.
function try_turn(d)
    local last = dir
    if turn_n > 0 then last = turn_q[turn_n] end
    if d == last or d == (last + 2) % 4 then return end   -- même sens ou demi-tour
    if turn_n < 2 then
        turn_n = turn_n + 1
        turn_q[turn_n] = d
    end
end

function read_input()
    for b = 0, 3 do
        if btnp(b, 0) then try_turn(BTN_DIR[b]) end
    end
end
```

`btnp(id, pad)` est vrai à la trame où un bouton s'enfonce : un bouton maintenu
met donc en file un seul virage, pas soixante. La file contient au plus deux virages :
au-delà, le serpent continuerait à tourner bien après que le joueur a
relâché. `BTN_DIR` associe les id de boutons matériels (0 Gauche, 1 Droite, 2 Haut,
3 Bas) à nos numéros de direction, et la boucle `for b = 0, 3` teste les
quatre boutons de la croix directionnelle.

`move_snake()` retire un virage de la file au début de chaque pas :

```lua
    if turn_n > 0 then
        dir = turn_q[1]
        turn_q[1] = turn_q[2]
        turn_n = turn_n - 1
    end
```

(La file a deux emplacements, donc « décaler vers le bas » tient en une affectation.) Enfin,
`read_input()` se place en haut de `update()`, *en dehors* de la minuterie de pas,
pour s'exécuter à chaque trame.

**Vous devriez maintenant voir** un serpent que vous pouvez diriger avec la croix directionnelle. Les virages
rapides (Haut puis Gauche en succession rapide) fonctionnent comme deux virages sur
des pas consécutifs, et appuyer sur la direction opposée à votre cap
ne fait rien.

## Étape 5 : nourriture, croissance et collisions

Trois nouvelles pièces : une **table d'occupation**, le placement de la nourriture, et la croissance.

Le serpent a besoin de savoir « cette case fait-elle partie de moi ? » pour deux raisons, toutes deux
importantes : mourir quand il se mord lui-même, et placer la nourriture sur une case
vide. Parcourir l'anneau serait lent ; gardez plutôt une seconde table,
`occ`, une entrée par case, `true` là où se trouve le serpent. Chaque déplacement met à jour
deux entrées, si bien que la table reflète toujours le serpent :

```lua
occ = {}                          -- occ[cell] vaut true là où se trouve le serpent

-- Associer une position de la grille à un emplacement de la table d'occupation (1 .. CAP)
function cell(x, y)
    return y * GRID_W + x + 1
end
```

(`occ` est remplie de `false` dans `init()` à côté de `body_x`, et vidée
de nouveau au début de chaque partie.)

**Le placement de la nourriture** doit éviter le corps. L'approche facile, *tirer des cases
au hasard jusqu'à en trouver une libre*, fonctionne jusqu'à ce que le serpent couvre la majeure partie du plateau,
puis perd du temps, et son temps d'exécution n'a pas de borne. Une meilleure
approche utilise exactement un nombre aléatoire : compter les cases libres, choisir la k-ième,
et parcourir la grille jusqu'à l'atteindre.

```lua
-- Poser un morceau de nourriture sur une case aléatoire que le serpent ne couvre pas.
-- Au lieu de deviner jusqu'à tomber sur une case libre, compter les cases libres,
-- choisir la k-ième, et parcourir la grille pour la trouver.
function place_food()
    local k = math.random(1, CAP - len)
    for i = 1, CAP do
        if not occ[i] then
            k = k - 1
            if k == 0 then
                food_x = (i - 1) % GRID_W
                food_y = math.floor((i - 1) / GRID_W)
                return
            end
        end
    end
end
```

`CAP - len` est le nombre de cases libres (le serpent en occupe exactement
`len`), et `math.random(m, n)` renvoie un entier de `m` à
`n` inclus. Le parcours visite au plus 544 cases, une fois par morceau de
nourriture : négligeable.

**La croissance et la collision** se rejoignent dans le déplacement. Réfléchissez à ce qui
se passe quand la tête entre dans une nouvelle case `(nx, ny)` :

* c'est un mur (hors de la grille) : mourir ;
* elle est occupée par le serpent : mourir, avec une exception, ci-dessous ;
* c'est la nourriture : grandir, c'est-à-dire *ne pas déplacer la queue* ;
* sinon : se déplacer normalement.

L'exception : quand le serpent ne grandit pas, sa queue quitte une case au
moment même où sa tête en entre dans une, si bien que la tête peut légitimement entrer dans la
case que la queue s'apprête à libérer (un serpent qui court après sa propre queue en
boucle serrée). Le code traite cela par un cas particulier :

```lua
    local tx = body_x[tail]
    local ty = body_y[tail]
    local grows = (nx == food_x and ny == food_y)

    local hit = occ[cell(nx, ny)]
    -- entrer dans la case que la queue s'apprête à quitter, c'est permis
    if hit and not grows and nx == tx and ny == ty then hit = false end
    if hit then
        new_game()                                        -- on s'est mordu : on recommence
        return
    end

    if not grows then
        occ[cell(tx, ty)] = false
        tail = tail % CAP + 1
    end
    head = head % CAP + 1
    body_x[head] = nx
    body_y[head] = ny
    occ[cell(nx, ny)] = true

    if grows then
        len = len + 1
        if len >= CAP then
            new_game()                                    -- le plateau est plein
        else
            place_food()
        end
    end
```

L'ordre compte : la case de la queue est libérée *avant* que la case de la tête soit
marquée, sinon une tête entrant dans l'ancienne case de la queue serait effacée
de `occ` aussitôt. La nouvelle nourriture est placée *après* l'enregistrement de la tête,
si bien qu'elle ne peut jamais tomber sous la tête.

`new_game()` vide maintenant aussi `occ`, marque les trois cases de départ, et
appelle `place_food()` ; `game_loop()` dessine la nourriture avec
`draw_tile(TILE_FOOD, food_x, food_y)` juste avant le serpent.

**Vous devriez maintenant voir** une pomme à un endroit aléatoire. La manger allonge le
serpent d'une case (il grandit par le bout de la queue, puisque la queue reste
en place pendant un pas) et une nouvelle pomme apparaît quelque part sur une case libre. Foncer dans
le mur ou dans votre propre corps relance la partie.

## Étape 6 : les états et la fin de partie

Comme Pong, le jeu a besoin d'états : un titre, le jeu, et un écran de fin de partie
qui ne relance pas la partie instantanément.

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Play: START
    Play --> Over: mur, propre corps ou plateau plein
    Over --> Title: START
```

Cette fois, le répartiteur est une **table de fonctions**. Les fonctions sont des
valeurs en Lua : une table indexée par l'état peut donc contenir la fonction de mise à jour
de chacun, et `update()` se réduit à un seul appel :

```lua
STATE_TITLE = 0
STATE_PLAY  = 1
STATE_OVER  = 2

state = STATE_TITLE
UPDATE = {}                       -- remplie par init() : une fonction par état
```

```lua
function update_title()
    if btnp(4, 0) then
        math.randomseed(system.frames())      -- varier les nombres aléatoires
        new_game()
    end
end

function update_play()
    read_input()
    step_timer = step_timer + 1
    if step_timer >= step_frames then
        step_timer = 0
        move_snake()
    end
end

function update_over()
    if btnp(4, 0) then state = STATE_TITLE end
end

function update()
    UPDATE[state]()
end
```

```lua
    -- dans init() :
    UPDATE[STATE_TITLE] = update_title
    UPDATE[STATE_PLAY]  = update_play
    UPDATE[STATE_OVER]  = update_over
```

La table est remplie dans `init()` plutôt qu'à l'endroit où elle est déclarée, pour que cela
ne s'exécute qu'une fois que toutes les fonctions au-dessus existent. `UPDATE[state]()` cherche
une fonction et l'appelle. START est le bouton 4 ; `new_game()` se termine par
`state = STATE_PLAY`.

Au lieu de relancer la partie, toucher un mur ou le corps (les appels à `new_game()`
dans `move_snake()`) appelle maintenant une nouvelle fonction, et le code de dessin
apprend à connaître les états et la tête morte :

```lua
function game_over()
    state = STATE_OVER
end
```

```lua
function draw_snake()
    local i = tail
    for n = 1, len - 1 do
        draw_tile(TILE_BODY, body_x[i], body_y[i])
        i = i % CAP + 1
    end
    local t = TILE_HEAD + dir
    if state == STATE_OVER and not won then t = TILE_DEAD end
    draw_tile(t, body_x[head], body_y[head])
end
```

Un indicateur `won` (une variable globale, remise à zéro dans `new_game()` et positionnée dans `move_snake()`
juste avant qu'il appelle `game_over()` quand le plateau est entièrement plein,
ce qui est la seule façon de « gagner » à Snake) choisit entre « GAME OVER » et « YOU FILLED THE
BOARD! ». Le `draw()` complet se trouve dans le listing final ; les textes du titre et de la fin
de partie sont des `print_centered(y, "...")`, avec la même fonction utilitaire que dans Pong.

**Vous devriez maintenant voir** un écran titre ; START lance une partie ; une collision
fige le plateau avec la tête aux yeux barrés et un message « GAME
OVER », et START ramène à l'écran titre.

## Étape 7 : score, vitesse et la question de l'allocation

Le score est simple : 10 points par morceau de nourriture, et chaque quatrième
morceau rend le serpent plus rapide d'une trame, jusqu'à une limite de 4 trames par
pas (15 cases par seconde). Dans la branche de croissance de `move_snake()` :

```lua
        len = len + 1
        eaten = eaten + 1
        score = score + POINTS
        if eaten % FOODS_PER_SPEEDUP == 0 and step_frames > MIN_STEP then
            step_frames = step_frames - 1
        end
        refresh_hud()
```

et `game_over()` met à jour le meilleur score (en mémoire, pour l'instant) :

```lua
function game_over()
    if score > best then
        best = score
        new_best = true
        refresh_hud()
    end
    state = STATE_OVER
end
```

La partie intéressante est `refresh_hud()` et l'endroit où elle est appelée. La
façon évidente de dessiner le score est une ligne dans `draw()` :

```lua
    print(8, 0, "SCORE " .. score)        -- une nouvelle chaîne à chaque trame
```

C'est le motif dont il faut apprendre à se méfier. `..` construit une nouvelle chaîne. Avec un
environnement d'exécution Lua classique, le ramasse-miettes la récupérerait un instant
plus tard. **v32lua, par défaut, n'a pas de ramasse-miettes.** Son tas est un
*allocateur par incrément* (*bump allocator*) : chaque allocation prend les mots libres suivants, et rien
n'est jamais rendu, si ce n'est que l'environnement d'exécution réutilise bien les blocs qu'une
table abandonne quand elle dépasse son stockage. (Les détails sont dans
[USAGE.md](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md#7-heap-management---gc)
et [13-memory-and-arenas.md](13-memory-and-arenas.fr.md).) Une chaîne créée
à chaque trame, 60 fois par seconde, est une fuite qui grossit jusqu'à ce que la console
affiche son écran rouge « out of memory » ; le temps que cela prend dépend de la
taille de la chaîne et de ce que le jeu alloue par ailleurs, mais c'est
inévitable, et cela arrivera au pire moment, au cours d'une longue session.

Il en va de même pour les tables. Voici une façon tentante d'écrire le corps du
serpent, comme une liste d'enregistrements :

```lua
body = {}
score = 0
function move_bad(nx, ny)
    local seg = { x = nx, y = ny }        -- une toute nouvelle table à chaque déplacement
    table.insert(body, 1, seg)            -- nouvelle tête en tête de liste
    table.remove(body)                    -- supprimer la queue
end
```

(Cela compile, et sur un Lua de bureau ce serait très bien.) Chaque déplacement crée une
nouvelle table. `table.remove` abandonne une *référence* à l'ancienne queue ; rien ne
récupère la mémoire. Comparez avec ce que nous avons écrit :

| | Allocation par trame / par déplacement | Comportement du tas |
|---|---|---|
| des enregistrements dans une liste | une table par déplacement, une chaîne par dessin du HUD | grossit sans limite |
| tableaux parallèles, un anneau et des chaînes en cache (ce chapitre) | aucune | stable après `init()` |

Les règles que suit le jeu final, et qui valent la peine d'être adoptées :

1. **Tout allouer au démarrage.** `body_x`, `body_y`, `occ`,
   `turn_q` et la table `UPDATE` sont créés une fois. La boucle qui les remplit
   dans `init()` les porte à leur taille complète (l'environnement d'exécution réutilise les
   blocs qu'ils dépassent, donc le coût de la croissance est faible), et à partir de là
   ils ne sont plus qu'*écrits*, jamais agrandis.
2. **Réutiliser les tables ; écraser au lieu de créer.** Déplacer le serpent
   écrase deux nombres et déplace deux indices.
3. **Mettre en cache les chaînes qui changent rarement.** `refresh_hud()` construit le
   texte du score seulement quand le score change (une fois par pomme, pas 60 fois
   par seconde) :

   ```lua
   function refresh_hud()
       -- construit une nouvelle chaîne : à appeler quand le score change, pas à chaque trame
       hud_text = "SCORE " .. score .. "   BEST " .. best
   end
   ```

   et `draw()` affiche le `hud_text` en cache. Les littéraux comme
   `"GAME OVER"` ne coûtent rien, car les chaînes littérales résident dans la
   ROM de la cartouche.
4. **Mesurer.** v32sim 20261124-dev et les versions suivantes peuvent surveiller le tas pendant
   l'exécution d'une cartouche (`v32sim --heap=PROG.asm PROG.v32` ; voir le document
   USAGE). Un chiffre `used` qui grimpe trame après trame est une fuite.

Il existe aussi des outils optionnels : compiler avec `--gc arena` vous donne
`arena.mark()` et `arena.release(m)`, qui libèrent *tout* ce qui a été
alloué entre les deux appels en une seule fois ; un jeu pourrait donc construire
librement des chaînes temporaires au cours d'une trame et les libérer à la fin.
C'est le sujet de
[13-memory-and-arenas.md](13-memory-and-arenas.fr.md), et le chapitre du
scroller l'utilise à chaque niveau. Une troisième voie est `--gc marksweep`, un [ramasse-miettes par
marquage et balayage](13-memory-and-arenas.fr.md#le-ramasse-miettes----gc-marksweep) :
avec lui, même `move_bad` tourne indéfiniment, au prix d'une pause chaque fois qu'il
collecte. Un serpent qui n'alloue rien n'a besoin ni de l'un ni de l'autre.

**Vous devriez maintenant voir** le score dans le coin augmenter à mesure que vous mangez,
et le serpent accélérer régulièrement.

## Étape 8 : un meilleur score sur la carte mémoire

La carte mémoire de Vircon32 est un petit stockage persistant, distinct de la
cartouche et de la RAM : ce que vous y écrivez survit à une extinction de la console. v32lua
l'expose sous la forme `memcard.*` :

| Appel | Ce qu'il fait |
|---|---|
| `memcard.save(value, position)` | écrit un mot à `position` |
| `memcard.load(position)` | lit un mot |
| `memcard.title(string)` | fixe le titre/l'identifiant de la carte (20 mots) |
| `ioports.mem.connected` | vrai si une carte est insérée |

Ce qu'il faut savoir, d'après la
[référence de l'API](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#memory-card-memcard) :

* **Adressage par mots.** Une position est un numéro de mot, pas un octet. La position
  0 est le premier mot de la *zone de données* ; le titre de la carte et quelques
  mots de gestion se trouvent avant, à des positions négatives que vous n'atteignez
  que délibérément.
* **Les nombres font l'aller-retour.** Un nombre sauvegardé avec une position explicite
  revient sous la forme du même nombre, lors de n'importe quelle session ultérieure. (Les chaînes et
  les tables sauvegardées de cette façon sont des pointeurs bruts et n'ont **pas** de sens
  après un redémarrage ; tenez-vous-en aux nombres pour les sauvegardes à position explicite.)
* **Le titre n'est pas le titre de la cartouche.** `memcard.title("...")` nomme
  les *données de sauvegarde* : une chaîne d'au plus 20 caractères (au-delà, elle est tronquée).
  Il est indépendant de `--#title`, qui nomme la cartouche. Un même jeu
  peut être joué avec plusieurs cartes, et une carte peut en principe être partagée
  entre plusieurs jeux : nous écrivons donc aussi un marqueur à nous.
* **`memcard.title()` sans argument renvoie une table fraîchement
  allouée** de 20 nombres. C'est une allocation : appelez-la une fois, jamais dans
  la boucle de jeu. (Nous n'en avons jamais besoin.)
* **Protégez-vous avec `ioports.mem.connected`**, un port booléen : sans carte
  insérée, il n'y a rien à lire ni à écrire.

Notre organisation tient en deux mots :

| Position | Contenu |
|---|---|
| 0 | `MAGIC`, le nombre 5459531 (`0x534E4B`, « SNK »), qui signifie « Snake a écrit cette carte » |
| 1 | le meilleur score |

Une carte vierge ou étrangère contient autre chose à la position 0 : le jeu
la traite donc comme n'ayant pas de meilleur score. Le marqueur est un nombre inférieur à
2^24 : il est donc représenté exactement par un flottant.

```lua
MAGIC = 5459531                   -- "SNK" (0x534E4B) : marque nos données de sauvegarde

function load_best()
    best = 0
    if ioports.mem.connected and memcard.load(0) == MAGIC then
        best = memcard.load(1)
    end
end

function save_best()
    if ioports.mem.connected then
        memcard.title("V32LUA SNAKE")
        memcard.save(MAGIC, 0)
        memcard.save(best, 1)
    end
end
```

`load_best()` est appelée une fois depuis `init()` (avant `refresh_hud()`, pour que
le premier écran titre l'affiche), et `save_best()` depuis `game_over()`
seulement quand le score a battu l'ancien record :

```lua
function game_over()
    if score > best then
        best = score
        new_best = true
        save_best()
        refresh_hud()
    end
    state = STATE_OVER
end
```

> [!NOTE]
> Si vous faites plus tard `--#include "memcard.lua"` depuis la bibliothèque de v32lua (voir
> [15-libraries-and-structure.md](15-libraries-and-structure.fr.md)), sachez
> que sa convention de signature réserve les positions 0 à 19 de la
> zone de données. Dans ce cas, commencez vos propres données à la position 20.

Les cartes mémoire sont traitées plus en détail dans
[14-tilemaps-and-saves.md](14-tilemaps-and-saves.fr.md).

**Vous devriez maintenant voir** le meilleur score sur l'écran titre, conservé d'une
partie à l'autre et, si une carte mémoire est branchée à l'émulateur ou à la
console, d'une session à l'autre. Un nouveau record affiche « NEW BEST SCORE! »
sur l'écran de fin de partie.

## Le listing complet

<details>
<summary>examples/snake/snake.lua (version finale, 344 lignes)</summary>

```lua
--#title "Snake"
--#version "1.0"
--#texture SHEET "assets/snake.png"

-- Snake pour Vircon32, écrit avec v32lua (API native).
-- La croix directionnelle dirige, START commence.  Le meilleur score est gardé sur la carte mémoire.

------------------------------------------------------------------------
-- Constantes
------------------------------------------------------------------------
SCREEN_W = 640
SCREEN_H = 360

CELL    = 20                      -- une case de la grille fait 20 x 20 pixels
GRID_W  = 32                      -- 32 colonnes ...
GRID_H  = 17                      -- ... et 17 lignes sous un HUD de 20 px
FIELD_Y = 20                      -- y à l'écran du haut de la grille
CAP     = GRID_W * GRID_H         -- le plus de cases que le serpent pourrait jamais remplir

-- Les directions sont numérotées 0..3, dans le sens horaire à partir de « droite ».  La tuile
-- de tête pour la direction d est TILE_HEAD + d, et l'opposée de d est (d + 2) % 4.
DIR_RIGHT = 0
DIR_DOWN  = 1
DIR_LEFT  = 2
DIR_UP    = 3
DX = { [0] =  1, 0, -1,  0 }
DY = { [0] =  0, 1,  0, -1 }
-- id de bouton de la manette (0 Gauche, 1 Droite, 2 Haut, 3 Bas) -> direction
BTN_DIR = { [0] = DIR_LEFT, DIR_RIGHT, DIR_UP, DIR_DOWN }

-- Planche de sprites : 7 tuiles en ligne.  Numéro de région = numéro de tuile.
TILE_BODY = 0
TILE_FOOD = 1
TILE_HEAD = 2                     -- 2..5 : droite, bas, gauche, haut
TILE_DEAD = 6
NUM_TILES = 7

START_STEP = 10                   -- trames entre deux déplacements au départ
MIN_STEP   = 4                    -- ... et au plus rapide
FOODS_PER_SPEEDUP = 4
POINTS     = 10

STATE_TITLE = 0
STATE_PLAY  = 1
STATE_OVER  = 2

MAGIC = 5459531                   -- "SNK" (0x534E4B) : marque nos données de sauvegarde

------------------------------------------------------------------------
-- État.  Chaque table est créée UNE FOIS, dans init(), puis réutilisée.
------------------------------------------------------------------------
state = STATE_TITLE
body_x = {}                       -- tampon circulaire : x de chaque case du corps
body_y = {}                       -- tampon circulaire : y de chaque case du corps
occ    = {}                       -- occ[cell] vaut true là où se trouve le serpent
head   = 1                        -- indice de la tête dans l'anneau
tail   = 1                        -- indice de la queue dans l'anneau
len    = 0
dir    = DIR_RIGHT
turn_q = { 0, 0 }                 -- virages en tampon (deux au plus)
turn_n = 0

food_x = 0
food_y = 0
step_frames = START_STEP
step_timer  = 0
eaten  = 0
score  = 0
best   = 0
new_best = false
won      = false
hud_text = "SCORE 0   BEST 0"
UPDATE = {}                       -- remplie par init() : une fonction par état

------------------------------------------------------------------------
-- Fonctions utilitaires
------------------------------------------------------------------------
-- Associer une position de la grille à un emplacement de la table d'occupation (1 .. CAP)
function cell(x, y)
    return y * GRID_W + x + 1
end

function print_centered(y, text)
    print((SCREEN_W - #text * 10) / 2, y, text)   -- police du BIOS : 10 px de large
end

function refresh_hud()
    -- construit une nouvelle chaîne : à appeler quand le score change, pas à chaque trame
    hud_text = "SCORE " .. score .. "   BEST " .. best
end

------------------------------------------------------------------------
-- Carte mémoire
------------------------------------------------------------------------
function load_best()
    best = 0
    if ioports.mem.connected and memcard.load(0) == MAGIC then
        best = memcard.load(1)
    end
end

function save_best()
    if ioports.mem.connected then
        memcard.title("V32LUA SNAKE")
        memcard.save(MAGIC, 0)
        memcard.save(best, 1)
    end
end

------------------------------------------------------------------------
-- Le serpent
------------------------------------------------------------------------
-- Poser un morceau de nourriture sur une case aléatoire que le serpent ne couvre pas.
-- Au lieu de deviner jusqu'à tomber sur une case libre, compter les cases libres,
-- choisir la k-ième, et parcourir la grille pour la trouver.
function place_food()
    local k = math.random(1, CAP - len)
    for i = 1, CAP do
        if not occ[i] then
            k = k - 1
            if k == 0 then
                food_x = (i - 1) % GRID_W
                food_y = math.floor((i - 1) / GRID_W)
                return
            end
        end
    end
end

function new_game()
    for i = 1, CAP do occ[i] = false end

    -- un serpent de 3 cases au milieu du terrain, vers la droite
    local y = math.floor(GRID_H / 2)
    for n = 1, 3 do
        body_x[n] = 8 + n
        body_y[n] = y
        occ[cell(8 + n, y)] = true
    end
    tail = 1
    head = 3
    len  = 3
    dir  = DIR_RIGHT
    turn_n = 0

    step_frames = START_STEP
    step_timer  = 0
    eaten = 0
    score = 0
    new_best = false
    won = false
    refresh_hud()
    place_food()
    state = STATE_PLAY
end

function game_over()
    if score > best then
        best = score
        new_best = true
        save_best()
        refresh_hud()
    end
    state = STATE_OVER
end

-- Essayer de mettre un virage en file.  Chaque virage est comparé à la direction
-- que le serpent AURA quand il y arrivera : le dernier virage en file, ou la
-- direction actuelle si rien n'est en file.
function try_turn(d)
    local last = dir
    if turn_n > 0 then last = turn_q[turn_n] end
    if d == last or d == (last + 2) % 4 then return end   -- même sens ou demi-tour
    if turn_n < 2 then
        turn_n = turn_n + 1
        turn_q[turn_n] = d
    end
end

function read_input()
    for b = 0, 3 do
        if btnp(b, 0) then try_turn(BTN_DIR[b]) end
    end
end

-- Un pas de jeu : prendre un virage dans la file, avancer la tête d'une
-- case, et soit grandir (nourriture mangée), soit avancer la queue juste derrière.
function move_snake()
    if turn_n > 0 then
        dir = turn_q[1]
        turn_q[1] = turn_q[2]
        turn_n = turn_n - 1
    end

    local nx = body_x[head] + DX[dir]
    local ny = body_y[head] + DY[dir]
    if nx < 0 or nx >= GRID_W or ny < 0 or ny >= GRID_H then
        game_over()                                       -- un mur touché
        return
    end

    local tx = body_x[tail]
    local ty = body_y[tail]
    local grows = (nx == food_x and ny == food_y)

    local hit = occ[cell(nx, ny)]
    -- entrer dans la case que la queue s'apprête à quitter, c'est permis
    if hit and not grows and nx == tx and ny == ty then hit = false end
    if hit then
        game_over()                                       -- on s'est mordu
        return
    end

    if not grows then
        occ[cell(tx, ty)] = false
        tail = tail % CAP + 1
    end
    head = head % CAP + 1
    body_x[head] = nx
    body_y[head] = ny
    occ[cell(nx, ny)] = true

    if grows then
        len = len + 1
        eaten = eaten + 1
        score = score + POINTS
        if eaten % FOODS_PER_SPEEDUP == 0 and step_frames > MIN_STEP then
            step_frames = step_frames - 1
        end
        refresh_hud()
        if len >= CAP then                                -- le plateau est plein
            won = true
            game_over()
        else
            place_food()
        end
    end
end

------------------------------------------------------------------------
-- Une fonction de mise à jour par état
------------------------------------------------------------------------
function update_title()
    if btnp(4, 0) then
        math.randomseed(system.frames())      -- varier les nombres aléatoires
        new_game()
    end
end

function update_play()
    read_input()
    step_timer = step_timer + 1
    if step_timer >= step_frames then
        step_timer = 0
        move_snake()
    end
end

function update_over()
    if btnp(4, 0) then state = STATE_TITLE end
end

function update()
    UPDATE[state]()
end

------------------------------------------------------------------------
-- Dessin
------------------------------------------------------------------------
function draw_tile(tile, x, y)
    spr(tile, x * CELL, FIELD_Y + y * CELL)
end

function draw_snake()
    local i = tail
    for n = 1, len - 1 do
        draw_tile(TILE_BODY, body_x[i], body_y[i])
        i = i % CAP + 1
    end
    local t = TILE_HEAD + dir
    if state == STATE_OVER and not won then t = TILE_DEAD end
    draw_tile(t, body_x[head], body_y[head])
end

function draw()
    ioports.gpu.clear(0xFF281818)
    if state == STATE_TITLE then
        print_centered(110, "S N A K E")
        print_centered(190, "PRESS START")
        print_centered(250, hud_text)
        return
    end

    rect(0, FIELD_Y - 1, SCREEN_W - 1, SCREEN_H - 1, 0xFF886644)
    print(8, 0, hud_text)
    draw_tile(TILE_FOOD, food_x, food_y)
    draw_snake()

    if state == STATE_OVER then
        if won then
            print_centered(130, "YOU FILLED THE BOARD!")
        else
            print_centered(130, "GAME OVER")
        end
        if new_best then print_centered(160, "NEW BEST SCORE!") end
        print_centered(200, "PRESS START")
    end
end

------------------------------------------------------------------------
-- Points d'entrée
------------------------------------------------------------------------
function init()
    -- définir une région du GPU par tuile de la planche de sprites
    ioports.gpu.texture = SHEET
    for i = 0, NUM_TILES - 1 do
        ioports.gpu.region = i
        ioports.gpu.minX = i * CELL
        ioports.gpu.minY = 0
        ioports.gpu.maxX = i * CELL + CELL - 1
        ioports.gpu.maxY = CELL - 1
        ioports.gpu.hotX = i * CELL            -- point d'ancrage = coin supérieur gauche
        ioports.gpu.hotY = 0
    end

    -- allouer une seule fois tout ce dont le jeu aura jamais besoin
    for i = 1, CAP do
        body_x[i] = 0
        body_y[i] = 0
        occ[i]    = false
    end

    UPDATE[STATE_TITLE] = update_title
    UPDATE[STATE_PLAY]  = update_play
    UPDATE[STATE_OVER]  = update_over

    load_best()
    refresh_hud()
end

function game_loop()
    update()
    draw()
end
```

</details>

## Compilez-le

Depuis `examples/snake/`, avec les DevTools de Vircon32 (`assemble`,
`packrom`, `png2vircon`) et `v32lua` dans votre `PATH` (voir
[02-installing.md](02-installing.fr.md)) :

```sh
python3 make_assets.py       # facultatif : demande Pillow ; snake.png est versionné
v32lua -o obj/snake.asm snake.lua
./Make.sh                    # sous Windows : Make.bat
```

La première exécution de `v32lua` écrit `obj/snake.asm`, `obj/snake.xml` et les
scripts de compilation `Make.sh` et `Make.bat` à côté de `snake.lua`. `Make.sh`
refait la compilation, assemble, convertit `assets/snake.png` avec
`png2vircon` et empaquette `bin/snake.v32` ; si `v32opt` est installé, il construit aussi
`bin/snakeOpt.v32`. Lancez le résultat dans l'émulateur Vircon32 ou dans
[v32sim](https://github.com/wedge1020/v32sim) ; pour voir le meilleur score
persister, lancez-le avec une carte mémoire branchée à l'émulateur. Voir
[04-build-pipeline.md](04-build-pipeline.fr.md) pour ce que fait chaque étape.
Le compilateur crée `obj/` et le script crée `bin/` ; `rm -rf bin
obj` supprime tout ce que la compilation a produit.

## Idées pour aller plus loin

* **Un sol en damier.** Ajoutez deux tuiles de sol à la planche, et dessinez-les.
  Pensez d'abord au coût : 544 appels à `spr()` par trame, c'est une
  bonne part du budget de 250 000 cycles d'une trame. Mesurez avec
  `system.cycles()`, ou dessinez le sol une seule fois dans un fond de la taille
  d'une texture, d'une autre manière.
* **Un mouvement fluide.** Dessinez la tête à mi-chemin entre deux cases à l'aide de
  `step_timer / step_frames`.
* **Du son.** Un bip quand le serpent mange et un son grave à sa mort, comme dans
  [Pong](10-tutorial-pong.fr.md#étape-7--effets-sonores).
* **Une pause.** Ajoutez un `STATE_PAUSE` activé et désactivé avec START pendant le jeu ; ce n'est
  qu'une entrée de plus dans `UPDATE`.
* **Des obstacles.** Placez quelques cases de mur dans `occ` au début d'une partie, et
  elles seront évitées par `place_food()` et fatales pour `move_snake()`
  sans aucun autre changement.
* **Un mode où l'on traverse les bords.** Remplacez le test des murs par une arithmétique modulaire sur
  `nx` et `ny`.
* **Une table des meilleurs scores** avec initiales : c'est là
  qu'interviennent `memcard.save(a_table)` (la forme sans position, qui ajoute à la suite)
  et `memcard.load_table(position)` ; voir
  [14-tilemaps-and-saves.md](14-tilemaps-and-saves.fr.md).
* **Deux joueurs sur les manettes 0 et 1**, chacun avec ses propres tampons circulaires.

---

← [10. Tutoriel : Pong](10-tutorial-pong.fr.md) · [Index](README.fr.md) · [12. Tutoriel : un scroller](12-tutorial-scroller.fr.md) →
