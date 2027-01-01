[English](08-input.md) | [Español](08-input.es.md) | **Français**

# 8. Les entrées

La console Vircon32 a exactement un type de périphérique d'entrée : la
**manette**, jusqu'à quatre. Chaque manette est purement numérique : une
croix directionnelle, Start, et les boutons A, B, X, Y, L et R. Il n'y a ni stick
analogique, ni sensibilité à la pression, ni vibration, ni clavier, ni souris. (Un clavier et
une souris *peuvent* atteindre un programme v32lua, mais seulement via du matériel supplémentaire ou un
émulateur modifié ; voir [la dernière section](#clavier-et-souris-v32io).)

Ce qui rend le modèle de la manette agréable, c'est la façon dont le matériel rend compte d'un
bouton : non pas 0 ou 1, mais un **nombre de trames**. Ce chapitre
explique ce codage, les deux couches que v32lua propose par-dessus
(`ioports.inp.*` et `btn()`/`btnp()`), les pièges liés à la sélection
de la manette que vous lisez, les entrées à deux joueurs, et le masque de bits compacté.

Ce document décrit v32lua `20270101-release`.

## Sommaire

- [Le modèle de la manette](#le-modèle-de-la-manette)
- [Ce que renvoie une lecture : les trames de maintien](#ce-que-renvoie-une-lecture--les-trames-de-maintien)
- [Sélectionner une manette](#sélectionner-une-manette)
- [Les ports bruts](#les-ports-bruts)
- [btn() et btnp()](#btn-et-btnp)
- [Appuyé à cette trame, maintenu, relâché, répété](#appuyé-à-cette-trame-maintenu-relâché-répété)
- [Deux joueurs et état de connexion](#deux-joueurs-et-état-de-connexion)
- [Le masque de bits : ioports.inp.inputs](#le-masque-de-bits--ioportsinpinputs)
- [Cas limites](#cas-limites)
- [Clavier et souris (v32io)](#clavier-et-souris-v32io)
- [Assembler le tout](#assembler-le-tout)

## Le modèle de la manette

Il y a quatre **ports** de manette (numérotés de 0 à 3) et onze commandes sur
chaque manette :

| Commande | Identifiant `btn()` | Nom du port brut |
|---|---|---|
| Gauche | 0 | `ioports.inp.left` |
| Droite | 1 | `ioports.inp.right` |
| Haut | 2 | `ioports.inp.up` |
| Bas | 3 | `ioports.inp.down` |
| Start | 4 | `ioports.inp.START` |
| A | 5 | `ioports.inp.A` |
| B | 6 | `ioports.inp.B` |
| X | 7 | `ioports.inp.X` |
| Y | 8 | `ioports.inp.Y` |
| L (gâchette gauche) | 9 | `ioports.inp.L` |
| R (gâchette droite) | 10 | `ioports.inp.R` |

> [!IMPORTANT]
> Ce sont les identifiants **matériels**, pas ceux de PICO-8 ou de TIC-80. Si vous avez
> porté une cartouche PICO-8 à la main, `btn(4)` est Start ici, pas un bouton de façade.
> (Les couches de compatibilité, `--#api "pico8"` et `--#api "tic80"`, utilisent
> leur propre numérotation ; ce tableau concerne l'API native.)

Les manettes sont lues de façon **figée** : la console échantillonne toutes les manettes une fois, au
début de la trame, donc chaque lecture au sein d'une trame voit les mêmes valeurs. Vous
pouvez les lire aussi souvent que vous le voulez sans effet sur le timing.

L'émulateur de bureau d'origine associe par défaut des touches à la première manette (elles peuvent
être reconfigurées) : les flèches pour la croix directionnelle, Entrée pour Start, et X, Z, S,
A, Q, W pour A, B, X, Y, L, R.

## Ce que renvoie une lecture : les trames de maintien

Un port de manette ne renvoie pas un booléen. Il renvoie un **nombre de trames
signé**, borné à plus ou moins 3600 :

| Valeur | Signification |
|---|---|
| `> 0` | Appuyé, depuis ce nombre de trames. `1` est la première trame où il était enfoncé. |
| `<= 0` | Non appuyé, depuis ce nombre de trames. `-1` est la première trame où il était relâché ; une manette jamais touchée lit `-3600`. |

Voyez cela comme un chronomètre qui tourne toujours : positif quand le bouton est maintenu, négatif
quand il est relâché. Un seul nombre vous dit trois choses : si le bouton
est enfoncé (`> 0`), s'il *vient* d'être enfoncé (`== 1`), et depuis combien de temps il
est dans son état actuel.

```mermaid
flowchart LR
    A["...<br/>-3<br/>-2<br/>-1"] -->|"appui"| B["1<br/>2<br/>3<br/>...<br/>60"] -->|"relâchement"| C["-1<br/>-2<br/>-3<br/>..."]
```

C'est pourquoi vous avez rarement besoin d'un état à vous :

| Vous voulez savoir | Test |
|---|---|
| Est-il maintenu ? | `ioports.inp.A > 0` |
| A-t-il été enfoncé à cette trame ? | `ioports.inp.A == 1` |
| A-t-il été relâché à cette trame ? | `ioports.inp.A == -1` |
| Maintenu depuis au moins une seconde ? | `ioports.inp.A >= 60` |
| Relâché récemment (double appui, fenêtre de combo) ? | `ioports.inp.A < 0 and ioports.inp.A > -10` |
| Répétition automatique pendant le maintien | `a == 1 or (a > 20 and (a - 20) % 6 == 0)` |

La dernière ligne est le schéma standard des menus : agir à la première trame, attendre 20
trames, puis répéter toutes les 6.

> [!WARNING]
> **Zéro est vrai en Lua.** `if ioports.inp.left then` est *toujours* vrai,
> car un bouton relâché est un nombre (`<= 0`), et tout nombre est
> vrai. Comparez toujours : `if ioports.inp.left > 0 then`. (`btn()` renvoie
> un vrai booléen et n'a pas ce piège.)

## Sélectionner une manette

Tous les ports `ioports.inp.*` lisent la manette **actuellement sélectionnée**. Sélectionnez-en
une en écrivant son numéro :

```lua
ioports.inp.gamepad = 1          -- à partir d'ici, left/right/A/... désignent la manette 1
local fire = ioports.inp.A
```

À savoir :

* Après une réinitialisation, la console sélectionne la manette 0. La sélection persiste jusqu'à ce que vous
  la changiez, y compris d'une trame à l'autre. Ne comptez pas sur le fait que quelqu'un d'autre
  l'a laissée à la valeur que vous attendez ; **fixez-la explicitement** au début du
  code qui lit une manette, en particulier dans une boucle sur plusieurs manettes.
* Lire `ioports.inp.gamepad` renvoie la dernière valeur que *vous* avez écrite, telle que
  la suit l'environnement d'exécution du compilateur (les émulateurs ne peuvent pas relire le port
  de façon fiable).
* Écrire un nombre hors de 0 à 3 est ignoré par le matériel.

## Les ports bruts

| Port | Type | Signification |
|---|---|---|
| `ioports.inp.gamepad` | entier, lecture/écriture | Manette sélectionnée, de 0 à 3 |
| `ioports.inp.status` | booléen, lecture | La manette sélectionnée est-elle connectée ? |
| `ioports.inp.left`, `right`, `up`, `down` | entier, lecture | Trames de maintien / de relâchement |
| `ioports.inp.A`, `B`, `X`, `Y`, `L`, `R`, `START` | entier, lecture | Même codage |
| `ioports.inp.inputs` | entier, lecture | Les onze en un seul masque de bits (plus bas) |

Les noms respectent la casse (`ioports.inp.START`, pas `.start`) ; un nom
erroné est une erreur de compilation qui liste les noms valides. Les ports se compilent en
une seule instruction `IN` (et une conversion en flottant), c'est donc la façon
la moins coûteuse de lire un bouton.

## btn() et btnp()

```lua
btn(id [, player])     -- vrai tant que le bouton est maintenu
btnp(id [, player])    -- vrai à la trame où il est enfoncé
```

Toutes deux prennent les identifiants du tableau ci-dessus et renvoient de vrais booléens. Elles sont
pratiques et lisibles :

```lua
if btn(0) then x = x - 2 end              -- Gauche maintenu
if btnp(5) then fire() end                -- A vient d'être enfoncé
if btnp(4, 1) then pause(1) end           -- Start sur la manette 1
```

Un `id` hors de 0 à 10 renvoie `false` au lieu de déclencher une erreur.

Comportements à connaître :

**`player` sélectionne la manette, et elle reste sélectionnée.** `btn(5, 1)` écrit
1 dans le port de manette et lit A. Un `btn(5)` ultérieur sans joueur lit
*lui aussi la manette 1*, car « omis » signifie « la manette sélectionnée en ce moment ».
Dans un jeu à deux joueurs, passez toujours `player`, ou écrivez
`ioports.inp.gamepad` vous-même une fois par manette et par trame.

**`btn()` équivaut à `>= 1`.** C'est exactement `ioports.inp.X > 0` pour le
port correspondant.

**`btnp()` a de la mémoire.** Le matériel indique les « trames de maintien », mais `btnp()`
travaille à partir de sa propre table « était-il enfoncé la dernière fois que j'ai regardé », une entrée
pour chacune des 4 x 11 paires manette/bouton, mise à jour *à chaque appel*.
Cela a des conséquences :

* **Appelez-la une fois par bouton et par trame.** Si vous appelez `btnp(5)` deux fois dans
  la même trame, le second appel renvoie `false` (le premier a déjà
  enregistré le bouton comme enfoncé). Stockez le résultat dans une locale.
* **État périmé après des trames sautées.** L'état mémorisé n'est
  rafraîchi que lorsque vous appelez `btnp` pour ce bouton. Si le bouton A est maintenu pendant que
  votre jeu est dans un état qui n'appelle jamais `btnp(5)` (par exemple une cinématique), et
  que vous entrez ensuite dans un état qui l'appelle, le premier appel voit « était relâché,
  maintenant enfoncé » et renvoie `true` immédiatement, comme si le joueur venait
  d'appuyer. Les joueurs le remarquent sous la forme d'un tir qui part à l'instant où un
  écran apparaît.
* Elle n'est pas du tout liée aux trames : seulement aux appels.

L'alternative sans état est `ioports.inp.A == 1`, qui demande directement au matériel
« est-ce la première trame où il est enfoncé ? ». Elle ne peut pas être périmée, car
le compteur du matériel tourne toujours, et elle fonctionne pour n'importe quelle manette.
(Elle n'est vraie qu'à la trame où l'appui a commencé ; donc si un état consomme un
appui et change d'état dans la même trame, le code de l'état suivant dans cette
même trame voit aussi `== 1`. Gérez-le en faisant la transition à la fin de la
trame, ou en sortant de la fonction.) Utilisez `btnp` pour la lisibilité et
`== 1` quand l'état périmé vous importe ou que vous voulez lire le compteur de maintien.

## Appuyé à cette trame, maintenu, relâché, répété

Mettons le codage au travail. Voici de petites recettes complètes dans le
style `game_loop()` du chapitre 6 :

```lua
local charge = 0

function game_loop()
    ioports.inp.gamepad = 0

    -- sauter à la trame où A est enfoncé ; aucun état nécessaire
    if ioports.inp.A == 1 then jump() end

    -- maintenir B pour charger un tir, relâcher pour tirer
    if ioports.inp.B > 0 then
        charge = ioports.inp.B               -- compte déjà les trames de maintien
        if charge > 90 then charge = 90 end  -- plafond à 1,5 s
    elseif ioports.inp.B == -1 and charge > 0 then
        fire(charge)                         -- la trame où il a été relâché
        charge = 0
    end

    -- curseur de menu avec répétition automatique
    local d = ioports.inp.down
    if d == 1 or (d > 20 and (d - 20) % 6 == 0) then
        cursor = cursor + 1
    end
end
```

La charge et la détection du double appui viennent gratuitement : le compteur *est* le
minuteur. Pour « appuyé au cours des 10 dernières trames », testez
`ioports.inp.A > 0 and ioports.inp.A <= 10`.

## Deux joueurs et état de connexion

Sélectionnez la manette, vérifiez qu'elle existe, lisez-la. Une boucle sur les manettes garde le
code identique pour chaque joueur :

```lua
local px = {100, 200, 300, 400}          -- une position par manette (indice pad + 1)

function game_loop()
    for pad = 0, 3 do
        ioports.inp.gamepad = pad
        if ioports.inp.status then       -- un vrai booléen : connectée ?
            local p = pad + 1
            if ioports.inp.left  > 0 then px[p] = px[p] - 3 end
            if ioports.inp.right > 0 then px[p] = px[p] + 3 end
        end
    end
end
```

* `ioports.inp.status` est un booléen (`true`/`false`, il est donc sûr dans un
  `if`). Une manette non connectée ignore les entrées et lit `-3600` sur chaque
  commande. Pour un écran « joueurs » qui permet de rejoindre la partie en appuyant sur Start,
  interrogez `status` et `START`.
* Ne supposez pas que les manettes sont connectées dans l'ordre. La manette 0 peut être absente alors que
  la manette 1 est présente (un joueur peut se brancher sur la deuxième prise).
* Rappelez-vous que `btn(id, pad)` et `btnp(id, pad)` laissent la manette sélectionnée.
  La boucle ci-dessus fixe la sélection à chaque itération, on peut donc les mélanger sans risque.

## Le masque de bits : ioports.inp.inputs

`ioports.inp.inputs` lit **les onze commandes de la manette sélectionnée en
une fois** et les compacte en un seul nombre, un bit chacune (1 = maintenu,
avec le même test `> 0` que `btn()`) :

| Bit | 10 | 9 | 8 | 7 | 6 | 5 | 4 | 3 | 2 | 1 | 0 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Commande | Gauche | Droite | Haut | Bas | Start | A | B | X | Y | L | R |

Le bit de l'identifiant *i* de `btn()` est donc `10 - i` :

```lua
local mask = ioports.inp.inputs
local a_down = (mask >> (10 - 5)) & 1      -- A a l'identifiant 5 : 1 s'il est maintenu
```

C'est un instantané du *maintien*, sans nombres de trames et sans version en masque de bits de
`btnp`. Il trouve sa place quand vous voulez traiter l'ensemble des entrées comme une seule
valeur : enregistrer un replay (stocker un nombre par trame),
passer les entrées à une fonction, ou détecter les fronts de tous les boutons à la fois :

```lua
local prev = 0
function game_loop()
    ioports.inp.gamepad = 0
    local mask     = ioports.inp.inputs
    local pressed  = mask & ~prev          -- bits qui viennent de passer de 0 à 1
    local released = prev & ~mask          -- bits qui viennent de passer de 1 à 0
    prev = mask
    if (pressed & 32) ~= 0 then jump() end -- bit 5 = A
end
```

Les opérateurs bit à bit fonctionnent ici car le masque est un petit entier (11 bits),
bien en deçà des 24 bits exacts du float32. Mettez des parenthèses autour des expressions
bit à bit que vous comparez, comme ci-dessus, pour que le regroupement soit sans ambiguïté.

> [!NOTE]
> Un système de replay construit là-dessus est minuscule : enregistrez `ioports.inp.inputs` dans une
> table à chaque trame, puis, à la relecture, décodez-le avec `(mask >> n) & 1`.
> Une console à 60 Hz fixes et `math.randomseed` avec une graine fixe rendent
> les replays déterministes (chapitre 6).

## Cas limites

* **Les deux directions à la fois.** Le matériel ne peut pas signaler Gauche et Droite
  (ou Haut et Bas) maintenus ensemble : appuyer sur l'un relâche son opposé. Vous
  n'avez jamais à résoudre le conflit.
* **Les manettes non connectées** lisent `-3600` partout et `status` vaut `false`.
* **`btn()` avec un mauvais identifiant** renvoie `false`. Un mauvais `player` passé à `btnp()` est
  ramené entre 0 et 3 pour la table d'état.
* **Les compteurs plafonnent à 3600** (une minute à 60 Hz) : un bouton maintenu plus longtemps
  reste à `3600`.
* **Les lectures sont figées.** Rien ne change pendant une trame ; un appui enfoncé
  puis relâché entre deux trames n'est pas vu.
* **Start.** Sur une vraie console, Start n'est ici qu'un bouton comme un autre ; rien
  dans v32lua ne met en pause pour vous dans l'API native (les couches PICO-8 et TIC-80
  le font, comme ces consoles). Implémentez vous-même un état de pause
  (chapitre 6).
* **Déconnexion en cours de partie.** Une manette qui disparaît lit `-3600` et `status`
  passe à `false`. Un jeu qui a besoin de deux joueurs devrait vérifier `status` à chaque
  trame et se mettre en pause, et pas seulement au démarrage.

## Clavier et souris (v32io)

> [!WARNING]
> **La console n'a ni clavier ni souris.** Les fonctions de cette
> section ne fonctionnent qu'avec un **adaptateur matériel v32io** (un clavier ou une
> souris USB que l'ordinateur voit comme une manette), ou un **émulateur modifié**
> (la branche `v32io` du fork ComputerSoftware de wedge1020, ou les sources de l'émulateur
> d'origine avec les correctifs v32io) qui lit le clavier et la souris de votre propre ordinateur.
> Sur l'émulateur d'origine, ou sur une vraie console, le
> programme se compile et s'exécute, mais **aucune touche n'est jamais enfoncée et la souris ne bouge
> jamais**. Un jeu qui les utilise devrait le dire et proposer aussi des commandes à la
> manette.

Le fonctionnement, en une phrase : le clavier ou la souris se fait passer pour une
manette, en utilisant les 11 commandes d'une manette comme 11 bits de données. L'environnement
d'exécution de v32lua le décode pour vous, une fois par trame, mais seulement si votre source utilise
ces fonctions (un programme qui ne les utilise pas n'embarque rien de ce code). Par
défaut, le clavier est lu sur le **port de manette 2** et la souris sur le
**port 3**, ce qui laisse les manettes 0 et 1 aux vrais contrôleurs. Changez-le avec les
options `--keyboard N` / `--mouse N`, les indications `--#keyboard N` / `--#mouse N`,
ou `kbd.port(n)` / `mouse.port(n)` à l'exécution. L'installation de
l'adaptateur ou de l'émulateur est décrite dans le fichier amont
[API.md](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#keyboard-and-mouse-what-you-need-v32io).

Une manette ordinaire laissée sur le port du clavier ou de la souris est lue comme l'un d'eux,
et ses boutons se transforment en touches aléatoires ; `kbd.connected()` et
`mouse.connected()` disent seulement qu'*une manette* est sur ce port.

**Clavier**

| Appel | Renvoie |
|---|---|
| `key([k])` | `true` tant que la touche `k` est maintenue (sans `k` : n'importe quelle touche) |
| `keyp([k [, hold, period]])` | `true` à la trame où `k` est enfoncée ; avec `hold` et `period`, se répète aussi pendant le maintien |
| `kbd.read()` | Caractère tapé suivant, sous forme de nombre (Maj et Verr. Maj appliqués), ou `nil` |
| `kbd.event()` | Événement suivant : `+code` appuyé, `-code` relâché, ou `nil` |
| `kbd.glyph(v)` | Le caractère de la police du BIOS pour une valeur de `kbd.read()`, ou `nil` pour une touche sans caractère |
| `kbd.port([n])`, `kbd.capslock()`, `kbd.connected()`, `kbd.clear()` | Port, Verr. Maj, périphérique présent, abandon des événements non lus |

`k` est un code de touche ou un littéral chaîne transformé en code à la compilation :
un caractère (`"a"`, `"/"`), ou un nom (`"up"`, `"enter"`, `"space"`,
`"escape"`, `"f1"` à `"f12"`, `"shift"`, `"ctrl"`, `"alt"`, ...). La table
complète des codes se trouve dans la
[référence amont](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#keyboard-key--keyp--kbd).

```lua
local text = ""

function game_loop()
    ioports.gpu.clear()

    if key("left")  or btn(0) then x = x - 2 end      -- clavier OU manette
    if key("right") or btn(1) then x = x + 2 end
    if keyp("space") or btnp(5) then fire() end
    if key("ctrl") and keyp("s") then save() end
    if keyp("down", 20, 4) then menu_next() end       -- se répète pendant le maintien

    -- texte tapé : lire chaque caractère en attente
    local c = kbd.read()
    while c do
        if c == 8 then                                -- Retour arrière
            text = string.sub(text, 1, -2)
        else
            local g = kbd.glyph(c)                    -- nil pour les touches sans caractère
            if g then text = text .. string.char(g) end
        end
        c = kbd.read()
    end
    print(0, 0, text)                                 -- dessiner la chaîne prête
    rectfill(#text * 10, 16, #text * 10 + 8, 18)      -- un curseur (aucune allocation)
end
```

**Souris**

| Appel | Renvoie |
|---|---|
| `mouse()` | `x, y, left, middle, right, scrollx, scrolly` (les boutons sont des booléens ; le défilement vaut toujours 0) |
| `mouse.pressed([b])`, `mouse.released([b])` | Un bouton de `b` (1 gauche, 2 droit, 4 milieu ; sommes permises) a été enfoncé / relâché à cette trame |
| `mouse.buttons()` | Boutons maintenus, sous la forme 1 + 2 + 4 |
| `mouse.delta()` | `dx, dy` : le mouvement de cette trame |
| `mouse.position([x, y])`, `mouse.bounds(x1, y1, x2, y2)`, `mouse.scale([n])` | Pointeur, ses limites, sa vitesse (2 pixels par pas par défaut) |
| `mouse.port([n])`, `mouse.connected()` | Port, périphérique présent |

Le périphérique indique un mouvement, pas une position ; l'environnement d'exécution tient donc un pointeur
qui démarre au centre de l'écran (320, 180) et reste dans l'écran par
défaut.

```lua
function game_loop()
    local x, y, left = mouse()
    if mouse.pressed(1) then click_at(x, y) end       -- le bouton gauche a été enfoncé
    if left then draw_at(x, y) end                    -- maintenu
    rectfill(x - 1, y - 1, x + 1, y + 1)              -- le pointeur
end
```

Quelques règles propres à ces périphériques :

* **Les deux doivent être lus à chaque trame**, sinon des événements sont perdus. Le compilateur
  le fait pour vous dans `game_loop()` et avant chaque `system.wait()` /
  `ioports.gpu.sync()` ; une boucle `__rawasm__("WAIT")` écrite à la main le
  sauterait.
* Ne lisez pas le port du clavier ou de la souris avec `btn()` ni
  `ioports.inp.*` : ses « boutons » sont des bits de données.
* Une fonction ou une globale à vous nommée `kbd` ou `mouse` remplace les
  fonctions intégrées (comme pour tout intrinsèque, chapitre 5).

La référence complète, avec les protocoles, se trouve en amont :
[Clavier](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#keyboard-key--keyp--kbd)
et
[Souris](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#mouse-mouse--mouse).

## Assembler le tout

[`examples/ch08-input/pads.lua`](examples/ch08-input/pads.lua) montre
l'ensemble à l'écran, sans ressources. L'écran est divisé en quatre
panneaux, un par manette. Pour chaque manette connectée, il affiche :

* l'état `ON` (tiré de `ioports.inp.status`), ou `--` et « not
  connected » ;
* les onze bits de `ioports.inp.inputs` sous forme de petits carrés (verts quand
  le bouton est maintenu), dans l'ordre du tableau ci-dessus ;
* les compteurs de trames bruts de A et B, que vous pouvez voir grimper pendant le maintien
  et devenir négatifs au relâchement ;
* un compteur « HITS » qui augmente chaque fois que A est enfoncé, avec le
  test sans état `== 1` ;
* un carré que vous déplacez avec la croix directionnelle (avec le test `> 0`), qui devient
  jaune ou bleu chaque fois que vous appuyez sur Start sur cette manette (avec
  `btnp(4, pad)`).

La manette 0 pilote en plus un menu de quatre éléments en bas à gauche avec la
recette de répétition vue plus haut (haut ou bas, répétition après 20 trames).

Il fixe explicitement `ioports.inp.gamepad = pad` au début de chaque itération
de boucle, comme recommandé, et affiche les nombres directement pour qu'aucune chaîne ne soit
allouée à chaque trame. Compilez-le avec :

```sh
v32lua --no-build-scripts -o obj/pads.asm pads.lua
```

<details>
<summary>Listing : pads.lua</summary>

```lua
--#title "Gamepads (chapter 8)"
--#version "1.0"

local PAD_W   = 160                 -- l'écran est divisé en 4 panneaux
local MIN_X, MAX_X = 8, 128
local MIN_Y, MAX_Y = 110, 230

local sq_x, sq_y = {}, {}           -- un carré par manette (indice pad + 1)
local presses    = {}               -- combien de fois A a été enfoncé
local ready      = {}               -- Start bascule cette valeur

local items  = {"START GAME", "OPTIONS", "HIGH SCORES", "QUIT"}
local cursor = 1

function init()
    ioports.gpu.bgcolor = 0xFF201020
    for p = 1, 4 do
        sq_x[p] = MIN_X + 52
        sq_y[p] = MIN_Y + 40
        presses[p] = 0
        ready[p] = false
    end
end

local function update_menu()
    -- la manette 0 doit être la manette sélectionnée ici
    local d = ioports.inp.down          -- trames de maintien (> 0) ou depuis le relâchement (< 0)
    local u = ioports.inp.up
    -- agir à la première trame, puis répéter toutes les 6 trames après 20 trames de maintien
    if d == 1 or (d > 20 and (d - 20) % 6 == 0) then
        cursor = cursor + 1
        if cursor > #items then cursor = 1 end
    end
    if u == 1 or (u > 20 and (u - 20) % 6 == 0) then
        cursor = cursor - 1
        if cursor < 1 then cursor = #items end
    end
end

local function draw_bits(x0, y0, mask)
    -- le bit 10 est Gauche ... le bit 0 est R (l'ordre des identifiants de boutons)
    for b = 0, 10 do
        local on = (mask >> (10 - b)) & 1
        local x = x0 + b * 13
        if on == 1 then
            rectfill(x, y0, x + 10, y0 + 10, rgba(90, 230, 130))
        else
            rectfill(x, y0, x + 10, y0 + 10, rgba(60, 60, 80))
        end
    end
end

function game_loop()
    ioports.gpu.clear()

    for pad = 0, 3 do
        ioports.inp.gamepad = pad                -- la sélectionner d'abord, à chaque trame
        local x0 = pad * PAD_W
        local p  = pad + 1

        print(x0 + 8, 8, "PAD")
        print(x0 + 48, 8, pad)

        if ioports.inp.status then               -- un vrai booléen
            print(x0 + 90, 8, "ON")

            -- mouvement d'après les compteurs de trames bruts : > 0 signifie maintenu
            if ioports.inp.left  > 0 then sq_x[p] = sq_x[p] - 3 end
            if ioports.inp.right > 0 then sq_x[p] = sq_x[p] + 3 end
            if ioports.inp.up    > 0 then sq_y[p] = sq_y[p] - 3 end
            if ioports.inp.down  > 0 then sq_y[p] = sq_y[p] + 3 end
            if sq_x[p] < MIN_X then sq_x[p] = MIN_X end
            if sq_x[p] > MAX_X then sq_x[p] = MAX_X end
            if sq_y[p] < MIN_Y then sq_y[p] = MIN_Y end
            if sq_y[p] > MAX_Y then sq_y[p] = MAX_Y end

            -- « == 1 » est la trame où un bouton a été enfoncé : aucun état nécessaire
            if ioports.inp.A == 1 then presses[p] = presses[p] + 1 end
            -- btnp() fait la même chose avec son propre état ; Start bascule ready
            if btnp(4, pad) then ready[p] = not ready[p] end

            draw_bits(x0 + 8, 40, ioports.inp.inputs)

            print(x0 + 8, 62, "A")
            print(x0 + 28, 62, ioports.inp.A)    -- trames de maintien, ou <= 0
            print(x0 + 8, 82, "B")
            print(x0 + 28, 82, ioports.inp.B)
            print(x0 + 80, 62, "HITS")
            print(x0 + 120, 62, presses[p])

            if ready[p] then
                rectfill(sq_x[p], sq_y[p], sq_x[p] + 15, sq_y[p] + 15, rgba(255, 210, 60))
            else
                rectfill(sq_x[p], sq_y[p], sq_x[p] + 15, sq_y[p] + 15, rgba(120, 170, 255))
            end
            if pad == 0 then update_menu() end
        else
            print(x0 + 90, 8, "--")
            print(x0 + 8, 130, "not connected")
        end
    end

    -- le menu (manette 0)
    for i = 1, #items do
        if i == cursor then
            ioports.gpu.multiply = rgba(255, 220, 0)
            print(20, 260 + i * 20 - 20, ">")
        end
        print(40, 260 + i * 20 - 20, items[i])
        ioports.gpu.multiply = 0xFFFFFFFF
    end
end
```

</details>

Comportement attendu : avec une
manette (ou le clavier de l'émulateur faisant office de manette), le premier panneau est actif et
les trois autres affichent « not connected ». Maintenez A et regardez son compteur augmenter
à chaque trame ; relâchez-le et il saute à un nombre négatif qui devient de plus en plus
négatif. La rangée de carrés reflète l'état des boutons. Si vous connectez une
deuxième manette, son panneau s'anime indépendamment.

La ligne `ioports.gpu.multiply` dans la boucle du menu mérite une remarque : print
dessine avec la couleur de multiplication courante, donc teinter la ligne sélectionnée tient en deux
écritures autour de l'appel, et la boucle la remet au blanc après chaque élément.

---

← [7. Le graphisme](07-graphics.fr.md) · [Index](README.fr.md) · [9. Le son](09-sound.fr.md) →
