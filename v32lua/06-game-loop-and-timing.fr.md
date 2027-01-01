[English](06-game-loop-and-timing.md) | [Español](06-game-loop-and-timing.es.md) | **Français**

# 6. La boucle de jeu et le timing

Un jeu Vircon32 est une boucle qui fait une quantité de travail bornée par trame
puis dit « j'ai fini » avec un `WAIT`. Tout ce qui touche au timing en
découle : la console a une horloge fixe, des budgets fixes et pas de delta de temps.
Ce chapitre explique le modèle de trame, les deux façons dont v32lua vous permet d'écrire
la boucle (`main()` ou `game_loop()`), comment compter le temps en trames, comment
structurer un jeu en états, comment fonctionnent les nombres aléatoires, et comment mesurer
quelle part d'une trame vous utilisez.

Ce document décrit v32lua `20270101-release`.

## Sommaire

- [Le modèle de trame](#le-modèle-de-trame)
- [Deux façons d'écrire la boucle](#deux-façons-décrire-la-boucle)
- [Ce que génère le compilateur](#ce-que-génère-le-compilateur)
- [Conception à pas fixe : le temps, ce sont des trames](#conception-à-pas-fixe--le-temps-ce-sont-des-trames)
- [Machines à états](#machines-à-états)
- [Les fonctions system](#les-fonctions-system)
- [Nombres aléatoires](#nombres-aléatoires)
- [Mesurer les performances](#mesurer-les-performances)
- [Assembler le tout](#assembler-le-tout)

## Le modèle de trame

La console exécute une **trame** à la fois, 60 fois par seconde. Une trame comporte
trois phases (voir [How a frame runs](../asmref.fr.md#déroulement-dune-trame) dans la
référence matérielle pour les règles précises) :

1. **Début de trame.** Le compteur de trames du minuteur avance, le compteur de cycles
   repart à 0, le budget de pixels du GPU est rechargé, le SPU produit l'audio de
   cette trame à partir des commandes que vous avez envoyées, et l'état des manettes est
   figé (ce que vous lisez ne change pas pendant la trame).
2. **Votre code s'exécute.** Le CPU exécute une instruction par cycle jusqu'à ce
   qu'il exécute `WAIT` (ou `HLT`), ou qu'il ait utilisé les 250 000
   cycles de la trame.
3. **Fin de trame.** La trame est terminée ; la suivante commence.

```mermaid
sequenceDiagram
    participant H as Console (début de trame)
    participant C as Votre code (CPU)
    participant G as GPU
    participant S as SPU
    H->>H: compteur de trames +1, compteur de cycles = 0
    H->>G: recharge du budget de pixels (2 073 600)
    H->>S: mixage de l'audio de cette trame
    H->>C: état des manettes figé, exécution
    C->>C: lecture des entrées, mise à jour de l'état du jeu
    C->>G: clear, spr(), print() ... (chacun dépense des pixels)
    C->>S: music.play(), sfx.play() ...
    C->>H: WAIT (le reste de la trame est sauté)
    Note over H,C: la trame suivante commence
```

Les budgets, d'après la référence matérielle
([System Quick Reference](../asmref.fr.md#aide-mémoire-du-système)) :

| Budget | Par trame | Par seconde |
|---|---|---|
| Cycles CPU | 250 000 | 15 000 000 |
| Pixels GPU | 9 x 640 x 360 = 2 073 600 | environ 124 millions |
| Échantillons audio par canal | 735 | 44 100 |

Deux conséquences façonnent chaque jeu :

* **Une trame qui finit en avance attend.** `WAIT` rend le reste de
  la trame ; la trame suivante ne commence pas plus tôt et n'est pas plus longue. C'est
  ce qui vous cale sur 60 FPS. Un jeu qui fait un dixième du travail
  permis tourne quand même exactement à 60 FPS.
* **Une trame qui déborde ralentit.** Si vous utilisez plus de 250 000
  cycles entre deux `WAIT`, vous manquez la cadence de 60 FPS et l'excédent
  se reporte sur la trame suivante ; le jeu tourne alors à 30 FPS (ou la fraction
  qui en résulte) et, selon l'endroit où tombe la limite de trame, une
  image à moitié dessinée peut être affichée. Il n'y a pas de saut de trames, ni de
  rattrapage. Les jeux à pas fixe tournent simplement plus lentement.

Un ordre de grandeur : le compilateur émet quelque chose comme 10 à 20
instructions pour une instruction simple comme `x = x + 1` (estimation d'après
l'assembleur généré ; cela varie selon les types et l'optimiseur). Cela place
le budget CPU entre quelques milliers et dix mille instructions simples par
trame, ce qui est généreux pour un jeu 2D mais pas illimité. Côté
GPU, un sprite de 32x32 coûte 1 024 pixels, donc une trame peut en contenir environ 2 000,
moins ce que coûte le fond : un effacement plein écran coûte
un demi-écran et une image plein écran un écran entier. Les dessins agrandis coûtent 15 %
de plus et les dessins tournés 25 % de plus. Quand le budget de pixels est épuisé, le
port `ioports.gpu.pixels` se lit -1 et les dessins suivants de cette trame sont
ignorés sans bruit.

## Deux façons d'écrire la boucle

v32lua a besoin d'au moins un point d'entrée, `main()` ou `game_loop()`, et
accepte une `init()` facultative devant l'un ou l'autre.

### `init()`

Si elle est présente, `init()` s'exécute exactement une fois, après que toutes les globales de premier niveau
ont été mises en place et avant le début de la boucle. C'est l'endroit pour définir les régions de
texture, fixer la couleur d'effacement, construire les réserves d'objets et lancer la musique.

### `game_loop()` : le harnais qui attend tout seul

Vous écrivez le travail d'une trame. Le compilateur l'enveloppe dans une boucle qui
l'appelle puis émet le `WAIT` :

```lua
local x = 0

function init()
    ioports.gpu.bgcolor = 0xFF000000
end

function game_loop()
    ioports.gpu.clear()
    x = (x + 2) % 640
    rectfill(x, 100, x + 15, 115)
end
```

Vous n'écrivez jamais `system.wait()` et vous ne pouvez pas l'oublier. C'est la
forme naturelle pour les jeux d'arcade et celle qu'utilisent la plupart des autres chapitres.
Elle correspond à `TIC()` dans TIC-80 et à `_draw()`/`_update()` dans PICO-8.

### `main()` : la boucle est à vous

Ici, votre fonction s'exécute une fois et le CPU s'arrête quand elle se termine ; vous
écrivez donc la boucle et le `WAIT` vous-même :

```lua
function init()
    ioports.gpu.bgcolor = 0xFF000000
end

function main()
    local x = 0
    while true do
        ioports.gpu.clear()
        x = (x + 2) % 640
        rectfill(x, 100, x + 15, 115)
        system.wait()                -- fin de trame : obligatoire
    end
end
```

Le compilateur vérifie que `main()` contient un `system.wait()` ou un
`ioports.gpu.sync()` (c'est la même instruction) et avertit sinon,
car sans lui le programme file à travers sa boucle sans cadence ou
se termine tout simplement. La vérification suit les appels à vos propres fonctions (directement,
et via d'autres fonctions), donc une attente dans une fonction auxiliaire que `main()` appelle
compte. L'avertissement est `main(): no WAIT or ioports.gpu.sync() found in
main() or in the functions it calls`. Si `main()` ou l'une de ces
fonctions appelle aussi via une variable, un champ de table ou une fermeture,
que la vérification ne peut pas suivre, le texte précise qu'il ne s'agit que d'une remarque
([chapitre 4](04-build-pipeline.fr.md#diagnostics---v--w--g-et-compagnie)).

Le style `main()` est rentable quand le déroulement est naturellement séquentiel :
un écran titre, puis un niveau, puis un écran de fin de partie, chacun avec sa propre boucle
et ses variables locales, et des fonctions bloquantes comme « attendre une seconde » :

```lua
local function wait_frames(n)
    for i = 1, n do system.wait() end
end

local function title()
    while not btnp(4) do             -- jusqu'à l'appui sur Start
        ioports.gpu.clear()
        print(250, 170, "PRESS START")
        system.wait()
    end
end

local function play()
    local t = 0
    while t < 300 do                 -- 5 secondes
        ioports.gpu.clear()
        print(10, 10, t)
        t = t + 1
        system.wait()
    end
end

function main()
    while true do
        title()
        play()
        wait_frames(60)              -- une pause d'une seconde
    end
end
```

Chaque boucle doit ici appeler `system.wait()` une fois par itération ; en oublier
un fige le jeu sur cet écran pour le reste du budget de la trame,
puis le fait tourner à une cadence bizarre.

> [!NOTE]
> Si vous déclarez à la fois `main()` et `game_loop()`, `main()` s'exécute et
> `game_loop()` n'est jamais appelée. Vous pouvez aussi appeler `system.wait()` dans
> `game_loop()` (cela termine simplement la trame plus tôt et le harnais attend
> la suivante), ce qui est parfois pratique pour une introduction bloquante.

### Lequel choisir ?

| | `game_loop()` | `main()` |
|---|---|---|
| Cadence des trames | Automatique | Vous écrivez `system.wait()` |
| État d'une trame à l'autre | Globales / locales de premier niveau | Les locales dans la boucle conviennent |
| Écrans / niveaux | Variable d'état + chaîne de `if` (plus bas) | Fonctions avec leurs propres boucles |
| Facile à oublier | Rien | Le `WAIT` |
| Comme les autres consoles imaginaires | Oui | Comme le `main()` du C |

Aucun n'est plus rapide. Choisissez celui qui se lit le mieux pour votre jeu ; vous pouvez
convertir l'un en l'autre mécaniquement.

## Ce que génère le compilateur

Pour les programmes `game_loop()`, le code de démarrage est, dans l'ordre : quelques
vérifications de cohérence de l'organisation de la ROM, un appel à l'initialiseur global (vos
instructions de premier niveau), un appel à `init()` si elle existe, puis cette boucle :

```text
__start:
    CALL  __function_game_loop    ; votre fonction
    WAIT                          ; fin de trame
    JMP   __start
    HLT                           ; (jamais atteint)
```

En termes Lua, c'est exactement :

```lua
-- (généré par le compilateur ; vous n'écrivez pas ceci)
-- ... initialisation des globales ...
-- init()                                  -- seulement si vous l'avez définie
while true do
    game_loop()
    system.wait()
end
```

Pour les programmes `main()`, le code de démarrage est le même jusqu'à `init()`, puis
vient `CALL __function_main` suivi de `HLT`. Rien d'autre n'est ajouté :
pas d'effacement implicite, pas de `WAIT` implicite ni d'étape de présentation.
Si votre programme utilise le clavier ou la souris v32io (chapitre 8), le
compilateur insère aussi une lecture des périphériques une fois par trame, avant votre code et
avant chaque `WAIT`.

Comme il n'y a pas d'effacement implicite, c'est **vous** qui décidez si une trame commence
sur un écran propre. La plupart des jeux appellent d'abord `ioports.gpu.clear()`. Ne pas
effacer est un effet légitime (traînées), et un effacement avec une couleur
translucide est un flou de mouvement bon marché (chapitre 7).

## Conception à pas fixe : le temps, ce sont des trames

La console est déterministe : chaque trame dure 1/60 s, et une trame qui
déborde s'allonge simplement. Le style idiomatique est donc le **pas fixe sans
delta de temps** :

* Exprimez les vitesses en **unités par trame** : `x = x + 2` fait 120 pixels par
  seconde. Convertissez depuis des secondes avec `n * 60`.
* Exprimez les durées en **trames** : un minuteur de 3 secondes vaut `180`.
* Ne multipliez jamais par le « temps écoulé ». Il n'y en a pas ; si vous en voulez un, il vaut
  toujours `1/60`.

Comptez le temps avec de simples variables, ou avec le compteur matériel
qui tourne en continu :

```lua
local cooldown = 0
local flash    = 0

function game_loop()
    if cooldown > 0 then cooldown = cooldown - 1 end
    if btn(5) and cooldown == 0 then
        cooldown = 15                       -- 0,25 s à 60 fps
        flash = 6
    end
    if flash > 0 then flash = flash - 1 end

    -- horloge d'animation tirée du compteur matériel : 0..3, 7,5 pas par seconde
    local anim = (system.frames() // 8) % 4
end
```

`system.frames()` donne « les trames depuis la mise sous tension » et continue de tourner quoi que
fasse votre programme ; il est idéal pour les astuces « toutes les N trames » et les animations
en boucle (`frames() // 8 % 4`). Deux mises en garde :

* Il compte depuis la mise sous tension, **pas depuis le début de votre jeu**, et le
  BIOS s'exécute en premier, donc il ne commence pas à 0 quand votre code commence. Pour
  un temps écoulé, enregistrez `local start = system.frames()` et faites la soustraction.
* Comme tout nombre, c'est un float32 : exact jusqu'à 16 777 216 trames (environ
  77 heures), ce qui n'est pas une limite pratique.

Une variable compteur que vous tenez vous-même (`frame = frame + 1` dans l'état
de jeu) fait tout aussi bien l'affaire et se met aussi en pause quand vous cessez de l'incrémenter,
ce que ne fait pas le compteur matériel. Utilisez celui qui correspond à ce que le temps
doive ou non se mettre en pause.

> [!TIP]
> Gardez une petite table de constantes nommées pour les durées
> (`local T_RESPAWN = 90`) plutôt que de semer des nombres magiques ; passer
> de 90 à 120 trames tient alors en une ligne.

## Machines à états

Sans coroutines, la façon standard de structurer un jeu est une **machine
à états** : une variable qui dit sur quel écran vous êtes, et une fonction de mise à jour
(et de dessin) par état.

```lua
local TITLE, PLAY, OVER = 1, 2, 3
local state = TITLE

function game_loop()
    ioports.gpu.clear()
    if state == TITLE then
        update_title()
    elseif state == PLAY then
        update_play()
        draw_play()
    else
        update_over()
    end
end
```

Chaque `update_*` gère ses propres entrées et décide des transitions en
affectant `state` (et en réinitialisant ce dont l'état suivant a besoin : scores,
minuteurs, réserve d'objets). Une variable `state` rend aussi la pause triviale : un
quatrième état qui ne fait que dessiner.

Pour de nombreux états, une table de fonctions garde `game_loop()` courte :

```lua
local states = {
    [TITLE] = update_title,
    [PLAY]  = update_play,
    [OVER]  = update_over,
}

function game_loop()
    ioports.gpu.clear()
    states[state]()
end
```

(Les tables de fonctions conviennent très bien. Appeler via une table coûte une recherche dans le hachage ou
le tableau plus un appel indirect ; la chaîne de `if` coûte quelques comparaisons.
Les deux sont très en dessous du budget de la trame.)

Réinitialisez le monde en entrant dans un état, pas en le quittant, pour que tous les
chemins d'entrée aboutissent au même résultat. Dans l'exemple plus bas, `start_game()` fait la
réinitialisation et initialise aussi le générateur de nombres aléatoires.

## Les fonctions system

Ce sont toutes des intrinsèques ; voir [api/native-api.md](api/native-api.fr.md)
pour la référence.

| Appel | Renvoie | Remarques |
|---|---|---|
| `system.wait()` | nil | `WAIT` : termine cette trame. Identique à `ioports.gpu.sync()`. |
| `system.halt()` | nil | `HLT` : arrête le CPU pour de bon (terminé, plus rien à dessiner). |
| `system.frames()` | nombre | Trames depuis la mise sous tension (`ioports.tim.frames`). Les `()` sont facultatives. |
| `system.cycles()` | nombre | Cycles CPU utilisés jusqu'ici **dans cette trame** (`ioports.tim.cycles`). Repart à 0 à chaque trame. |
| `system.date()` | chaîne, année, mois, jour | `"YYYY-MM-DD"`, puis trois nombres. Horloge temps réel. |
| `system.time()` | chaîne, heure, minute, seconde | `"HH:MM:SS"`, puis trois nombres. |

`date()` et `time()` renvoient **quatre** valeurs, avec la chaîne formatée
en premier ; pour obtenir les nombres, sautez-la :

```lua
local _, year, month, day       = system.date()
local _, hour, minute, second   = system.time()
```

Il s'agit d'une horloge temps réel, pas d'un compteur depuis le démarrage, et ce sont des décodeurs
fixes : il n'y a pas de chaîne de format comme pour `os.date`. `system.frames` et
`system.cycles` ne sont pas non plus l'heure réelle ; utilisez les trames pour le temps
du jeu, et l'horloge seulement pour des choses comme une fonctionnalité « quotidienne » ou une initialisation du générateur.

Pour les noms à la manière du C issus de portages, il existe une bibliothèque facultative,
[`lib/time.lua`](https://github.com/wedge1020/v32lua/blob/main/lib/time.lua),
incluse avec `--#include "time.lua"`. Elle définit `frames_per_second`,
`frame_time`, `get_frame_counter()`, `end_frame()`, `sleep(frames)` (une
boucle de `system.wait()`), et `translate_date()` / `translate_time()`, qui
découpent les mots compactés `ioports.tim.date` / `ioports.tim.time` en une
table. (`--#include` et l'emplacement de la bibliothèque sont traités aux chapitres 2 et 15.)

## Nombres aléatoires

Deux interfaces, un seul générateur en dessous.

| Appel | Renvoie |
|---|---|
| `math.random()` | flottant dans `[0, 1)` |
| `math.random(n)` | entier dans `[1, n]` |
| `math.random(m, n)` | entier dans `[m, n]` |
| `math.randomseed(x)` | initialise le générateur |
| `ioports.rng.value` | la valeur brute suivante, un entier de 1 à 2 147 483 646 |
| `ioports.rng.seed = x` | l'initialise (écriture seule) |

`math.random` est construit directement sur le port du générateur aléatoire matériel de la console (le
code généré lit `RNG_CurrentValue` et le réduit), et
`math.randomseed` écrit dans le même port : c'est le même registre que
`ioports.rng.value` et `ioports.rng.seed`, donc les deux interfaces partagent
un seul générateur. Réinitialiser par l'une ou l'autre redémarre la suite pour les deux,
et une lecture de `ioports.rng.value` entre deux appels à `math.random()`
change ce que renvoie le second. Vérifié sur v32sim : après
`ioports.rng.seed = 5`, deux lectures de `ioports.rng.value` donnent `5` et
`241355` ; avec un appel à `math.random()` entre les deux lectures, la seconde
lecture donne `913028992` à la place, car l'appel a consommé une valeur.

Ce qu'est le générateur matériel
([RNG dans la référence matérielle](../asmref.fr.md#rng)) : un simple générateur
congruentiel linéaire. Conséquences :

* **Il est déterministe depuis la réinitialisation.** Après la mise sous tension, la suite est la
  même à chaque fois (les premières valeurs brutes sont 1, 48271, 182605794, ...), donc un
  jeu qui n'initialise jamais le générateur se joue de façon identique à chaque démarrage. Très bien pour une
  démo ou un replay ; en général, ce n'est pas ce que vous voulez.
* **Initialisez-le à partir de quelque chose qui varie.** L'horloge
  (`math.randomseed(ioports.tim.time)`) ou, mieux pour un jeu, le compteur
  de trames au moment où le joueur appuie sur Start (comme le fait `dodge.lua` plus bas) :
  il dépend du temps passé sur l'écran titre.
* **Une graine de 0 est ignorée** (elle bloquerait le générateur). **Une graine
  négative compte pour sa valeur absolue :** depuis `20261128-dev`,
  `math.randomseed(-5)` initialise exactement comme `math.randomseed(5)` (un test
  qui lisait `ioports.rng.value` juste après chaque appel a obtenu `5` les deux fois).
  L'écriture brute `ioports.rng.seed = x` ne le fait pas ; le port se contente
  d'effacer le bit de signe de ce qu'on lui donne. Une graine qui
  n'est pas un nombre (comme la chaîne que renvoie d'abord `system.time()`) se
  rabat sur un mélange de la date et de l'heure (le compilateur avertit quand il voit
  que c'est le cas).
* **Réduisez avec un modulo, pas un masque.** `math.random(n)` réduit la valeur
  brute modulo `n` ; si vous utilisez vous-même `ioports.rng.value`, faites de même
  (`% n`), car les bits de poids faible de ce genre de générateur sont faibles et
  `& mask` les exposerait.

Pour un niveau reproductible ou un replay, initialisez avec une valeur fixe
(`math.randomseed(1234)`) au début et appelez `math.random` dans le même
ordre.

## Mesurer les performances

Deviner n'est pas fiable ; Vircon32 vous donne deux compteurs exacts.

**CPU : `system.cycles()`.** Il compte les cycles depuis le début de la trame.
Lisez-le en toute dernière chose avant la fin de la trame, et vous avez le coût CPU
de la trame :

```lua
function game_loop()
    -- ... mise à jour et dessin ...
    used = system.cycles()          -- une globale ; lisez-la à la trame suivante
end
-- 250000 est la limite ; used / 250000 est la fraction de la trame
```

(Avec `main()`, lisez-le juste avant `system.wait()`.) Affichez la valeur de la
trame précédente dans la trame suivante, comme le fait `dodge.lua` avec son compteur
sur le bouton Y. Gardez à l'esprit qu'une mesure inclut le propre travail de début de trame
du compilateur, qui est faible.

**GPU : `ioports.gpu.pixels`.** C'est le budget de pixels *restant*, donc
la dépense vaut `2073600 - ioports.gpu.pixels` :

```lua
local spent = 2073600 - ioports.gpu.pixels
-- 2073600 vaut neuf écrans complets ; spent / 230400 est le nombre d'« écrans dessinés »
```

Une valeur de -1 signifie que vous avez épuisé le budget et que les dessins suivants ont été abandonnés. Si
des sprites disparaissent à la fin de votre ordre de dessin (les derniers dessinés),
c'est le symptôme.

**Vérification au niveau de la trame.** Si tout le jeu se met soudain à tourner à mi-vitesse,
vous avez débordé. Un test grossier qui ne demande aucun compteur :

```lua
local f0 = system.frames()
heavy_function()
local frames_taken = system.frames() - f0   -- 0 = tient dans cette trame
```

Si `frames_taken` est supérieur à 0, la fonction a franchi une limite de trame.

> [!TIP]
> L'optimiseur [v32opt](https://github.com/wedge1020/v32opt) (chapitre
> 16) réduit le nombre d'instructions du code généré, ce qui fait baisser
> directement la mesure de cycles. Mesurez avec et sans lui.

## Assembler le tout

[`examples/ch06-game-loop/dodge.lua`](examples/ch06-game-loop/dodge.lua)
est un jeu complet sans ressources : esquivez les blocs qui tombent avec Gauche et
Droite. Il illustre chaque idée de ce chapitre :

* `init()` construit une **réserve** de 12 tables de blocs une seule fois ; `game_loop()` ne fait que
  les réutiliser, donc rien n'est alloué par trame.
* Une **machine à états** `TITLE`/`PLAY`/`OVER`, avec `start_game()` comme
  point de réinitialisation à l'entrée.
* Un mouvement **à pas fixe** en pixels par trame, et le temps tenu comme un nombre
  de trames (`frame // 60` donne les secondes de survie).
* L'**initialisation** du générateur aléatoire à partir de `system.frames()` quand le joueur commence.
* Une fréquence d'apparition et une vitesse des blocs qui augmentent avec le compteur de trames.
* Un **compteur de performances** (appuyez sur Y) qui affiche le `system.cycles()` de la
  trame précédente et la dépense en pixels.
* Du texte affiché en séparant étiquette et nombre (`print(60, 10, frame // 60)`)
  pour que l'affichage tête haute n'alloue pas de chaînes à chaque trame.

Compilez-le (les scripts Make sont facultatifs ; aucune ressource n'est nécessaire) :

```sh
v32lua --no-build-scripts -o obj/dodge.asm dodge.lua
```

<details>
<summary>Listing : dodge.lua</summary>

```lua
--#title "Dodge (chapter 6)"
--#version "1.0"

local SW, SH   = 640, 360       -- taille de l'écran
local PLAYER_W = 32
local PLAYER_Y = 320
local NBLOCKS  = 12             -- taille de la réserve : les tables sont créées une fois, dans init()

local TITLE, PLAY, OVER = 1, 2, 3
local state = TITLE

local px              -- x du joueur (bord gauche)
local blocks          -- réserve de blocs qui tombent
local frame           -- trames passées dans PLAY
local spawn_every     -- trames entre deux apparitions, diminue avec le temps
local score, best = 0, 0
local show_meter = false
local cycles_used, pixels_used = 0, 0

function init()
    ioports.gpu.bgcolor = 0xFF201020
    blocks = {}
    for i = 1, NBLOCKS do
        blocks[i] = {active = false, x = 0, y = 0, w = 24, speed = 3}
    end
end

local function start_game()
    px = (SW - PLAYER_W) // 2
    frame = 0
    spawn_every = 40
    score = 0
    for i = 1, NBLOCKS do blocks[i].active = false end
    -- Le générateur part de la même valeur à chaque démarrage. Initialisez-le
    -- avec le compteur de trames : il dépend du temps passé sur l'écran titre.
    math.randomseed(system.frames())
    state = PLAY
end

local function spawn()
    for i = 1, NBLOCKS do
        local b = blocks[i]
        if not b.active then
            b.active = true
            b.w = math.random(16, 48)
            b.x = math.random(0, SW - b.w)
            b.y = -20
            b.speed = 2 + math.random() * 3 + frame / 1200
            return
        end
    end
end

local function update_title()
    if btnp(4) or btnp(5) then start_game() end
end

local function update_play()
    -- mouvement : pixels par trame (il n'y a pas de delta de temps)
    if btn(0) then px = px - 5 end
    if btn(1) then px = px + 5 end
    if px < 0 then px = 0 end
    if px > SW - PLAYER_W then px = SW - PLAYER_W end

    frame = frame + 1
    if frame % spawn_every == 0 then
        spawn()
        if spawn_every > 12 and frame % 300 == 0 then
            spawn_every = spawn_every - 4        -- accélère toutes les 5 secondes
        end
    end

    for i = 1, NBLOCKS do
        local b = blocks[i]
        if b.active then
            b.y = b.y + b.speed
            if b.y > SH then
                b.active = false
            elseif b.y + 20 > PLAYER_Y and b.y < PLAYER_Y + 16
                   and b.x < px + PLAYER_W and b.x + b.w > px then
                state = OVER
                score = frame // 60                  -- secondes entières de survie
                if score > best then best = score end
            end
        end
    end
end

local function update_over()
    if btnp(4) or btnp(5) then state = TITLE end
end

local function draw_play()
    for i = 1, NBLOCKS do
        local b = blocks[i]
        if b.active then
            rectfill(b.x, b.y, b.x + b.w, b.y + 20, rgba(230, 90, 60))
        end
    end
    rectfill(px, PLAYER_Y, px + PLAYER_W, PLAYER_Y + 16, rgba(90, 220, 140))
end

function game_loop()
    ioports.gpu.clear()                              -- utilise bgcolor

    if state == TITLE then
        update_title()
        print(250, 120, "D O D G E")
        print(190, 170, "Left/Right to move, Start to play")
        print(250, 220, "BEST")
        print(310, 220, best)
    elseif state == PLAY then
        update_play()
        draw_play()
        print(10, 10, "TIME")
        print(60, 10, frame // 60)
    else
        update_over()
        draw_play()
        print(240, 140, "GAME OVER")
        print(240, 170, "SURVIVED")
        print(330, 170, score)
        print(190, 220, "Start to return to the title")
    end

    -- Y active/désactive le compteur de performances (chiffres de la trame précédente).
    if btnp(8) then show_meter = not show_meter end
    if show_meter then
        print(10, 330, "CYC")
        print(60, 330, cycles_used)
        print(220, 330, "PIX")
        print(270, 330, pixels_used)
    end
    cycles_used = system.cycles()
    pixels_used = 2073600 - ioports.gpu.pixels
end
```

</details>

Comportement attendu : un écran titre avec le meilleur score ; après Start, un
bloc vert en bas se déplace de 5 pixels par trame avec la croix directionnelle pendant que
des blocs orange tombent, de plus en plus souvent avec le temps ; en toucher un affiche
« GAME OVER » et le nombre de secondes de survie ; Start ramène à l'écran
titre. Appuyer sur Y affiche les mesures de cycles et de pixels en bas de l'écran.

Quelques idées à essayer :

* Montez `NBLOCKS` à 200 et faites apparaître les blocs plus vite, puis observez le compteur de cycles.
* Remplacez `print(60, 10, frame // 60)` par `print(10, 10, "TIME " .. frame // 60)`
  et réfléchissez à la quantité de RAM que cela alloue en une session de dix minutes
  (le chapitre 13 fait le calcul).
* Convertissez-le de `game_loop()` vers `main()` avec une fonction par écran.

---

← [5. Lua sur Vircon32](05-lua-on-vircon32.fr.md) · [Index](README.fr.md) · [7. Le graphisme](07-graphics.fr.md) →
