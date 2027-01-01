[English](13-memory-and-arenas.md) | [Español](13-memory-and-arenas.es.md) | **Français**

# 13. Mémoire, arènes et ramasse-miettes

Tout programme Lua qui tourne plus de quelques minutes doit répondre à
une question : où va la mémoire ? Le vrai Lua répond avec un
ramasse-miettes. v32lua n'en fait pas tourner, sauf si vous le demandez. Ce chapitre
explique comment la RAM de la Vircon32 est organisée, ce qui alloue et ce qui
n'alloue pas, ce que fait l'allocateur par défaut, comment le mode optionnel **arène**
(`--gc arena`) vous permet de libérer des groupes entiers d'objets en quelques
instructions, et ce que fait et coûte le **ramasse-miettes** optionnel (`--gc marksweep`).
Il se termine par les habitudes qui gardent le tas d'un jeu stable.

Il décrit v32lua `20270101-release`. La gestion du tas est un domaine qui
change d'une version à l'autre : les nombres exacts de mots ci-dessous valent donc « au
moment de l'écriture » ; les règles, elles, sont stables.

## Sommaire

- [La carte de la RAM](#la-carte-de-la-ram)
- [Ce qui alloue et ce qui n'alloue pas](#ce-qui-alloue-et-ce-qui-nalloue-pas)
- [L'allocateur par défaut](#lallocateur-par-défaut)
- [Choisir un mode de tas](#choisir-un-mode-de-tas)
- [Manquer de mémoire](#manquer-de-mémoire)
- [Le mode arène](#le-mode-arène)
- [Motif : une arène par trame](#motif--une-arène-par-trame)
- [Motif : une arène par niveau](#motif--une-arène-par-niveau)
- [L'imbrication, et l'ordre des marques](#limbrication-et-lordre-des-marques)
- [Le danger des références pendantes](#le-danger-des-références-pendantes)
- [Ce que l'environnement d'exécution protège pour vous](#ce-que-lenvironnement-dexécution-protège-pour-vous)
- [`--gc-check`](#--gc-check)
- [Le ramasse-miettes : `--gc marksweep`](#le-ramasse-miettes----gc-marksweep)
- [Mesurer le tas](#mesurer-le-tas)
- [Les stratégies qui gardent le tas stable](#les-stratégies-qui-gardent-le-tas-stable)
- [Aide-mémoire](#aide-mémoire)

## La carte de la RAM

La Vircon32 a 4 194 304 mots de RAM (4M mots, 16 Mo), adressés de
`0x00000000` à `0x003FFFFF` (voir la
[carte de la mémoire](../asmref.fr.md#carte-de-la-mémoire-de-vircon32)). L'unité est le *mot* :
32 bits, exactement la taille d'une valeur Lua dans v32lua (voir le
[NaN-boxing](16-advanced-features.fr.md#le-nan-boxing-avec-un-peu-de-détail)).
Tout ce qui suit se compte en mots, pas en octets.

v32lua organise la RAM ainsi :

```text
0x00000000  word 0     HEAP_POINTER   the current top of the heap
            words 1-2  FTOA_SCRATCH_PTR_A / _B   number-to-text buffers
            words 3..  runtime state (print state, gamepad state,
                       multi-value return buffer, caches ...)
                       your globals: one word each
                       the free-list words (23) and, in arena mode,
                       the arena words (19), in marksweep mode
                       the collector's words (7)
HEAP_START  ------------------------------------------------------
            the heap, growing UP    tables, RAM strings, closures
                  |
                  v
                  ... free space ...
                  ^
                  |
            the stack, growing DOWN   call frames, locals, spills
0x003FFFFF  ------------------------------------------------------
            (the stack starts here at reset)
```

```mermaid
flowchart TB
    A["0x00000000 : HEAP_POINTER, mots de travail"]
    B["état de l'environnement d'exécution et vos variables globales"]
    C["mots des listes libres, mots de l'arène ou du ramasse-miettes (--gc)"]
    D["HEAP_START : le tas croît vers le haut"]
    E["espace libre"]
    F["la pile croît vers le bas"]
    G["0x003FFFFF : sommet de la pile au reset"]
    A --> B --> C --> D --> E --> F --> G
```

Quelques faits qui en découlent :

* **Les variables globales sont fixes.** Chaque variable globale est un mot à une adresse
  fixée à la compilation. Un `local` au niveau du chunk (un `local` en dehors de toute fonction)
  est promu en variable globale : il vit donc ici aussi. `HEAP_START` est
  calculé après la génération de tout le code ; dans un petit programme, il se situe
  à environ 150 à 170 mots (par exemple `0x9A` pour `pool_demo.lua` et
  `0xAA` pour `frame_arena.lua`, qui a aussi les mots de l'arène). Avec
  `--gc marksweep`, il est au moins au mot 256.
* **Les variables locales et les trames d'appel vivent sur la pile**, pas sur le tas. Elles sont
  libérées automatiquement quand la fonction retourne.
* **Le tas et la pile croissent l'un vers l'autre.** L'allocateur
  refuse de fournir un bloc qui arriverait à moins de 1 024 mots du
  pointeur de pile courant (il garde cet écart comme marge de sécurité), et passe
  plutôt à l'écran de manque de mémoire. Pour autant que le source le montre, cette
  vérification à l'allocation est le *seul* endroit où la profondeur de la pile est examinée :
  une récursion qui s'emballe n'est pas signalée comme telle et peut écraser des données du tas
  avant qu'une allocation ne s'en aperçoive.
* **La ROM est ailleurs.** Votre code, les chaînes littérales et les données des cartes de tuiles se trouvent
  dans la ROM de la cartouche, à partir de `0x20000000`, pas en RAM. Elles ne coûtent
  rien en RAM.
* **Le mot 0 contient le sommet du tas.** `arena.mark()` renvoie exactement ce
  nombre ; `arena.used()`, c'est ce nombre moins `HEAP_START`.

Avec la couche d'interopérabilité avec le C (voir le
[chapitre 16](16-advanced-features.fr.md#interopérabilité-c-v32ffi)), l'organisation va
changer (le C garde le bas de la RAM et v32lua commence au-dessus d'une réserve).
Cette fonctionnalité n'est pas encore utilisable au moment de l'écriture, et tout ce
chapitre décrit l'organisation sans elle.

## Ce qui alloue et ce qui n'alloue pas

Le tas contient trois sortes d'objets : les **tables**, les **chaînes en RAM** et
les **fermetures**. Tout le reste est gratuit.

| Opération | Alloue ? | Remarques |
| --- | --- | --- |
| Nombres, booléens, `nil` | non | Un mot, stocké sur place. |
| Les chaînes **littérales** (`"GAME OVER"`) | non | Elles vivent en ROM, dédupliquées. Les passer et les stocker est gratuit. |
| Les fonctions simples (`function f() end`) et leurs appels | non | Une valeur de fonction est une adresse en ROM. Les appels, les retours et les variables locales utilisent la pile. |
| Lectures et écritures `ioports.*`, `btn()`, `spr()`, `rectfill()`, `print(x, y, n)` | non | Compilés en instructions de port ou en appels à l'environnement d'exécution qui utilisent des tampons fixes. Le `print` d'un nombre passe par un tampon de travail partagé. |
| `{}` | oui | Un en-tête de 5 mots (indicateurs, longueur, pointeur de tableau, pointeur de hachage, métatable). |
| Premier élément de tableau (`t[1] = x`) | oui | Un nouveau bloc de tableau : 8 mots au minimum, puis doublement (16, 32, ...). |
| Première clé de type chaîne (`t.x = 1`) | oui | Un bloc de hachage : 2 + 2 x capacité mots, capacité 8 au départ (18 mots, de la place pour 4 clés), puis doublement (34, 66, ...). |
| Un constructeur de table `{x = 1, y = 2}` | oui | L'en-tête plus les blocs dont les entrées ont besoin : 5 + 18 = 23 mots pour jusqu'à 4 clés de type chaîne. |
| `a .. b`, `s = s .. c` | oui | Un mot **par caractère** plus un terminateur : `"SCORE " .. 120` fait 10 mots. |
| `tostring(n)` | oui | Environ 5 mots pour un nombre typique (l'environnement d'exécution rend la fin inutilisée de son tampon). |
| Les méthodes de chaîne qui renvoient une chaîne (`sub`, `upper`, `lower`, `rep`, `gsub`, `reverse`), `string.format` | oui | Les chaînes font un mot par caractère : les chaînes longues coûtent donc cher. |
| Une fermeture (une valeur de fonction qui capture une variable locale) | oui | Un enregistrement de 2 + (nombre de variables capturées) mots. |
| Une variable locale capturée par une fermeture | oui | Une boîte d'un mot, allouée chaque fois que la déclaration de la variable locale s'exécute. |
| `memcard.title()`, `memcard.load_table()` | oui | Une nouvelle table à chaque appel. |
| `setmetatable(t, mt)` | non | Elle stocke un pointeur dans le cinquième mot de l'en-tête. |
| Agrandir une table | oui, mais voir plus bas | Le nouveau bloc, plus grand, est alloué, et l'ancien bloc est rendu à la liste libre. |

(Les nombres de mots sont ceux de `--gc none` et de `--gc arena`. Avec
[`--gc marksweep`](#le-ramasse-miettes----gc-marksweep), chaque bloc prend
2 mots de plus.)

Deux conséquences méritent d'être dites clairement.

D'abord, **les chaînes ne sont pas bon marché**. Une chaîne en RAM coûte un mot entier par
caractère. Une ligne de HUD construite à chaque trame avec `..` coûte dix ou vingt
mots *par trame* dans le mode par défaut, et la mémoire n'est jamais rendue.
À soixante trames par seconde, cinq lignes de ce genre font environ 4 800 mots par
seconde ; un tas de 4M mots serait plein en un quart d'heure environ. (C'est
une illustration avec des nombres ronds, pas une mesure.)

Ensuite, **les nombres sont gratuits**. Quand une valeur peut être un nombre, faites-en un
nombre. Un état `STATE_PLAYING = 2` ne coûte rien ; un état `"playing"`
ne coûte rien non plus (c'est un littéral en ROM), mais `"play" .. "ing"`, si.

> [!TIP]
> Pour dessiner un libellé et un nombre, appelez `print` deux fois (`print(8, 8,
> "SCORE")`, `print(72, 8, score)`) au lieu de `print(8, 8, "SCORE " ..
> score)`. `print` formate un nombre au moyen d'un tampon partagé et n'alloue
> rien ; le `..` alloue une nouvelle chaîne à chaque trame.

## L'allocateur par défaut

Sans option (`--gc none`), le tas est un **allocateur par incrément** (*bump allocator*) doté d'une
petite couche de recyclage. Comprendre ces deux parties dissipe l'essentiel du
mystère.

**L'incrément.** `HEAP_POINTER` (le mot 0 de la RAM) contient l'adresse du premier
mot libre. Pour allouer `n` mots, l'environnement d'exécution (`__malloc` dans
`src/runtime/memory.s`) vérifie que `HEAP_POINTER + n` reste plus de
1 024 mots sous le pointeur de pile, puis renvoie l'ancien
`HEAP_POINTER` et lui ajoute `n`. Cela fait une douzaine d'instructions.
Rien n'est jamais recherché, découpé ou fusionné sur ce chemin.

**Le recyclage.** La seule chose que l'environnement d'exécution libère *effectivement*, ce sont les déchets qu'il
connaît avec certitude : quand une table dépasse son bloc de tableau ou de hachage, l'ancien
bloc va dans une **liste libre** (`__mfree`), et `tostring` rend
la fin inutilisée de son tampon de nombre. L'allocation suivante, de n'importe quelle
sorte (une chaîne, une table, une fermeture), regarde d'abord dans les listes libres :

* les blocs libres sont rangés dans 22 classes de taille (la classe k contient les blocs de
  2^k à 2^(k+1)-1 mots) ;
* elle prend le premier des quatre premiers blocs de sa propre classe qui est
  assez grand, sinon la tête de la classe plus grande non vide suivante,
  sinon elle incrémente ;
* un bloc pris dans la liste est découpé, et un reste de deux mots ou
  plus retourne dans la liste de sa classe.

L'effet : une table agrandie élément par élément jusqu'à 64 éléments coûte
environ 75 mots de tas au lieu d'environ 128, parce que les tableaux de 8, 16 et
32 mots qu'elle laisse derrière elle sont réutilisés. Le coût de cette fonctionnalité est de
23 mots de RAM et d'environ deux instructions par allocation tant que rien
n'a été libéré.

Ce qui n'est **pas** recyclé : une table, une chaîne ou une fermeture que vous cessez simplement
de référencer. Dans ce mode, rien ne la cherche : elle reste donc sur le tas
jusqu'au reset de la console.

```mermaid
flowchart LR
    S["demande d'allocation : n mots"] --> Q{"listes libres vides ?"}
    Q -- oui --> B["incrémenter HEAP_POINTER de n"]
    Q -- non --> F{"bloc adapté trouvé dans une classe de taille ?"}
    F -- oui --> T["prendre et découper le bloc"]
    F -- non --> B
    B --> C{"HEAP_POINTER + n à moins de 1024 mots de SP ?"}
    C -- oui --> O["écran de manque de mémoire"]
    C -- non --> R["renvoyer l'ancien HEAP_POINTER"]
```

## Choisir un mode de tas

`--gc none`, l'allocateur décrit ci-dessus, est l'un des trois modes. Un
programme en utilise un, choisi avec `--gc MODE` ou une indication `--#gc MODE`
(la ligne de commande l'emporte sur l'indication) :

| Mode | Ce qu'il libère | Ce qu'il coûte | Bon pour |
| --- | --- | --- | --- |
| `none` (par défaut) | les blocs qu'une table qui grandit a dépassés | rien | les jeux qui allouent au démarrage et réutilisent |
| [`arena`](#le-mode-arène) | tout ce qui a été créé depuis une marque, quand *vous* le décidez | quelques instructions par marque et par libération, quelle que soit la quantité ; une règle à suivre | les déchets à durée de vie connue : une trame, un niveau |
| [`marksweep`](#le-ramasse-miettes----gc-marksweep) | tout ce que le programme ne peut plus atteindre, de lui-même | une pause de temps en temps, 2 mots par bloc | les programmes dont les durées de vie sont difficiles à suivre, les portages, les prototypes |

Le mode par défaut n'est pas un ramasse-miettes, pour deux raisons qui découlent de la
machine. Un ramasse-miettes doit examiner chaque mot vivant, et 250 000 cycles
par trame ne vont pas loin quand les données vivantes sont volumineuses. Et la pause tombe
sur une trame que vous n'avez pas choisie, alors qu'un jeu veut que chaque trame
coûte à peu près autant que les autres.

Ce qu'un jeu de console a d'habitude à la place, c'est de la *structure* : les choses naissent
à des moments connus (un niveau commence, une trame commence) et meurent ensemble (le
niveau se termine, la trame se termine). C'est exactement ce qu'exploite une arène. Quand
vos données n'ont pas cette forme, utilisez le ramasse-miettes.

## Manquer de mémoire

Quand une allocation ne peut pas être satisfaite, `__malloc` saute vers le
gestionnaire de manque de mémoire. Il ne renvoie jamais 0 à l'appelant : il n'existe donc aucun
cas où une allocation ratée corromprait silencieusement quelque chose. Le gestionnaire
efface l'écran en rouge foncé et affiche, avec la police du BIOS :

```text
V32LUA PANIC
RUNTIME ERROR: OUT OF MEMORY -- HEAP WORDS USED:
<number>
```

puis attend indéfiniment (`WAIT` dans une boucle). Le nombre est la valeur courante de
`HEAP_POINTER`, une adresse absolue en RAM : il inclut donc les
mots situés sous `HEAP_START`. Si vous voyez cet écran dans un jeu qui tourne
depuis un moment, vous avez une fuite (une allocation dans un chemin exécuté à chaque trame ; avec
`--gc marksweep`, quelque chose qui ne cesse de grossir et qui est toujours référencé) ; si
vous le voyez au début d'un niveau, vous avez construit quelque chose de trop gros.

Le même style d'écran est utilisé pour les autres erreurs d'exécution :
`ATTEMPT TO CALL A NON-FUNCTION VALUE`, `ATTEMPT TO INDEX A NON-TABLE
VALUE`, les erreurs du `for` numérique, les erreurs d'arène ci-dessous et les
messages `CART ERROR` de la vérification au démarrage. Il n'y a pas de `pcall` ; une
erreur d'exécution met fin au programme. Voir le
[chapitre 16](16-advanced-features.fr.md#débogage) pour savoir comment trouver la
ligne du source.

## Le mode arène

Compilez avec `--gc arena` (ou mettez `--#gc arena` dans le source ; la
ligne de commande l'emporte sur l'indication) pour obtenir trois fonctions :

```lua
local m = arena.mark()   -- ouvrir une arène ; renvoie un nombre
-- ... allouer librement : chaînes, tables, fermetures ...
arena.release(m)         -- libérer tout ce qui a été alloué depuis la marque m
arena.used()             -- mots du tas utilisés en ce moment
```

Sans `--gc arena`, un programme qui mentionne `arena.*` échoue à la compilation
avec `arena.mark() needs arena mode: compile with --gc arena or add a
--#gc arena hint`. (Une variable globale ou une table à vous nommée `arena` garde
son nom.) Les fonctions marchent dans tous les modes d'API : natif, PICO-8 et
TIC-80.

Ce qu'elles font, exactement :

| Appel | Effet |
| --- | --- |
| `arena.mark()` | Empile le sommet courant du tas (`HEAP_POINTER`) sur une petite pile de marques ouvertes et le renvoie **sous forme de simple nombre**. C'est une poignée d'instructions. |
| `arena.release(m)` | Cherche `m` parmi les marques ouvertes. Elle ferme cette marque et toutes celles ouvertes après elle, et ramène `HEAP_POINTER` à `m`. Tout ce qui a été alloué depuis disparaît, en une seule fois ; la durée ne dépend pas de la quantité allouée. Renvoie `nil`. |
| `arena.used()` | `HEAP_POINTER - HEAP_START`, sous forme de nombre. Les mots des listes libres comptent comme utilisés, car le sommet du tas n'a pas bougé. |

Les règles que l'environnement d'exécution fait respecter :

* Au plus **16 marques** peuvent être ouvertes à la fois. Une dix-septième arrête le
  programme avec un `ARENA ERROR: TOO MANY OPEN arena.mark()s (16)` en rouge.
* `m` doit être une marque **ouverte**. Libérer quelque chose qui n'a jamais été une
  marque, ou libérer deux fois la même marque, arrête le programme avec `ARENA ERROR:
  arena.release(m): m IS NOT AN OPEN MARK`.
* Comme une marque n'est qu'un nombre, vous pouvez la garder n'importe où : dans une variable locale,
  une variable globale, une upvalue ou une table. Ce n'est une référence à rien.

L'arène n'est pas un objet ; c'est un *sommet de tas mémorisé*. La libérer
ramène le pointeur de tas en arrière, et les allocations suivantes écrasent les
mots libérés. C'est pourquoi c'est si peu coûteux, et aussi pourquoi vous devez être sûr
que rien ne pointe encore dans la zone libérée (voir
[le danger](#le-danger-des-références-pendantes)).

```mermaid
sequenceDiagram
    participant G as Code du jeu
    participant H as Tas (HEAP_POINTER)
    Note over H: sommet = 1000
    G->>H: m = arena.mark()
    Note over H: marques = [1000], sommet = 1000
    G->>H: construire une chaîne de 10 mots
    G->>H: construire une table à 2 champs (23 mots)
    Note over H: sommet = 1033
    G->>H: arena.release(m)
    Note over H: de nouveau sommet = 1000, marques = []
    G->>H: l'allocation suivante réutilise 1000 et au-delà
```

## Motif : une arène par trame

Le gain le plus facile : ouvrez une arène en haut de la trame et libérez-la en
bas. Chaque chaîne, table et fermeture créée par la trame disparaît, et
le tas a exactement la même taille au début de chaque trame.

```lua
--#gc arena

function game_loop()
    local m = arena.mark()

    ioports.gpu.clear("black")
    print(8, 8, "SCORE " .. score)       -- chaîne temporaire

    arena.release(m)
end
```

Le programme complet est
[`examples/ch13-arenas/frame_arena.lua`](examples/ch13-arenas/frame_arena.lua) :

<details>
<summary>frame_arena.lua</summary>

```lua
--#title "Ch13: per-frame arena"
--#gc arena

-- L'usage le plus simple d'une arène : tout ce qu'une trame alloue (ici, les
-- chaînes construites pour le HUD) est libéré à la fin de cette trame, si bien que
-- le tas a la même taille au début de chaque trame.

score  = 0          -- les nombres n'allouent jamais : on peut les garder n'importe où
frames = 0
base   = 0          -- tas utilisé avant la première trame

function init()
    ioports.gpu.clear("black")
    base = arena.used()
end

function game_loop()
    local m = arena.mark()          -- ouvrir l'arène de la trame

    frames = frames + 1
    score  = score + 10

    ioports.gpu.clear("black")

    -- chaque ".." crée une nouvelle chaîne en RAM, tostring() d'un nombre aussi
    print(8,  8, "SCORE " .. score)
    print(8, 24, "FRAME " .. frames .. "  TIME " .. tostring(system.frames()))
    print(8, 40, "HEAP IN USE " .. arena.used())     -- grossit tant que l'arène est ouverte

    arena.release(m)                -- en une fois : toutes ces chaînes ont disparu

    -- après la libération, le tas est revenu là où il en était au début de la trame
    if arena.used() ~= base then
        print(8, 56, "LEAK")
    end
end
```

</details>

Compilez-le avec

```sh
v32lua --no-build-scripts -o frame_arena.asm frame_arena.lua
```

Trois détails du programme méritent d'être remarqués.

* Les nombres `score` et `frames` sont des variables globales et sont écrits à chaque
  trame. Pas de problème : un nombre est une valeur, pas un pointeur.
* `print(8, 40, "HEAP IN USE " .. arena.used())` affiche le tas
  *à l'intérieur* de l'arène, qui est plus grand que `base` ; le test `LEAK` après
  la libération montre qu'il est revenu à `base`.
* La libération est la dernière chose de la trame, mais elle vient **avant** tout
  `WAIT`. `game_loop()` émet son `WAIT` après avoir retourné : plus rien de
  ce qu'a créé la trame n'est alors nécessaire.

> [!NOTE]
> Si votre fonction de trame met du travail en file pour plus tard (par exemple, le mode
> TIC-80 avec `--tic80-commit` rejoue ses appels de dessin après le retour de `TIC()`),
> une chaîne que vous avez passée à un `print` mis en file doit survivre à la
> libération. Dans ce mode, libérez la marque de la trame *précédente* au début
> du `TIC()` suivant. Voir
> [`doc/USAGE.md`](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md#7-heap-management---gc)
> pour l'exemple.

## Motif : une arène par niveau

Un niveau est l'autre durée de vie naturelle. Tout ce qui est construit quand le niveau
commence (la liste des ennemis, la copie de la carte, les chaînes générées) vit jusqu'à la
fin du niveau. Une arène de trame s'imbrique à l'intérieur.

Le piège, c'est l'endroit *d'où* les données du niveau sont référencées. Si vous stockez
la liste des ennemis dans une variable globale, celle-ci survit à l'arène du niveau, ce qui est
exactement la référence pendante de la section suivante. Le motif qui
fonctionne consiste à garder les données du niveau dans des **variables locales d'une fonction qui exécute
tout le niveau**, et à ne renvoyer que des nombres :

```lua
function play_level(n)
    local level_mark = arena.mark()

    local enemies = {}                       -- vit dans l'arène du niveau
    for i = 1, 8 + n * 4 do
        enemies[i] = { x = i * 20, y = 40, alive = true }
    end

    while level_not_over do
        local frame_mark = arena.mark()      -- imbriquée : cette trame seulement
        -- ... mettre à jour et dessiner à l'aide de enemies ...
        print(8, 8, "LEVEL " .. n)           -- chaîne temporaire
        arena.release(frame_mark)
        system.wait()
    end

    arena.release(level_mark)                -- tout le niveau
    return n + 1                             -- seul un nombre sort
end
```

Cela demande un `main()` qui boucle et appelle `system.wait()` lui-même, plutôt
que le point d'entrée `game_loop()`, car la fonction du niveau doit rester
sur la pile d'appels d'une trame à l'autre (voir le
[chapitre 6](06-game-loop-and-timing.fr.md) pour les deux styles de point d'entrée). Le
programme complet est
[`examples/ch13-arenas/level_arena.lua`](examples/ch13-arenas/level_arena.lua).

<details>
<summary>level_arena.lua</summary>

```lua
--#title "Ch13: level + frame arenas"
--#gc arena

-- Deux arènes imbriquées.  play_level() ouvre l'arène du NIVEAU : la table
-- des ennemis et chacun de ses ennemis y vivent.  À l'intérieur, chaque trame ouvre une
-- arène de TRAME pour les chaînes qu'elle construit.  Rien de ce qui est créé dans l'une ou l'autre
-- n'est stocké dans une variable globale : la liste des ennemis est une variable locale de play_level(), et
-- seuls de simples nombres sortent de la fonction.

kills = 0                -- un nombre : on peut le garder dans une variable globale

function play_level(n)
    local level_mark = arena.mark()

    local enemies = {}
    for i = 1, 8 + n * 4 do
        enemies[i] = { x = i * 20, y = 40 + (i % 5) * 30, alive = true }
    end
    local left = #enemies

    while left > 0 do
        local frame_mark = arena.mark()
        ioports.gpu.clear("black")

        for i = 1, #enemies do
            local e = enemies[i]
            if e.alive then
                e.x = e.x + 1
                if e.x > 600 then e.x = 0 end
                rectfill(e.x, e.y, e.x + 8, e.y + 8, rgba(255, 80, 80))
            end
        end

        if btnp(5) then                      -- A : retirer un ennemi
            enemies[left].alive = false
            left = left - 1
            kills = kills + 1
        end

        print(8,  8, "LEVEL " .. n .. "  LEFT " .. left)
        print(8, 24, "KILLS " .. kills .. "  HEAP " .. arena.used())

        arena.release(frame_mark)            -- les chaînes de la trame
        system.wait()
    end

    arena.release(level_mark)                -- tout le niveau
    return n + 1                             -- un nombre
end

function main()
    local level = 1
    while true do
        -- écran titre
        while not btnp(5) do
            ioports.gpu.clear("black")
            print(8, 8, "PRESS A TO PLAY LEVEL")
            system.wait()
        end
        level = play_level(level)
    end
end
```

</details>

Ce programme compile avec `--gc-check` et passe sans erreur : la table des
ennemis est une variable locale, les écritures dans `enemies[i]` et `e.x` ont lieu dans l'arène du
niveau (le conteneur et la valeur sont tous deux plus récents que la marque de l'arène
de trame, ou la valeur est un nombre), et la seule variable globale écrite
(`kills`) contient un nombre.

## L'imbrication, et l'ordre des marques

Les marques forment une pile. Trois règles couvrent presque tous les bogues.

1. **Libérez dans l'ordre inverse.** La marque que vous libérez devrait être
   la plus intérieure des marques ouvertes. Libérer une marque extérieure *ferme aussi toutes les marques
   ouvertes après elle*, et libère leur mémoire. Libérer ensuite une marque intérieure
   est alors une erreur (`m IS NOT AN OPEN MARK`).
2. **Une arène ouverte à l'intérieur d'une autre meurt avec elle.** C'est l'erreur
   classique :

   ```lua
   function game_loop()
       local fm = arena.mark()         -- arène de trame
       if need_new_level then
           level_mark = arena.mark()   -- BOGUE : ouverte À L'INTÉRIEUR de l'arène de trame
           build_level()
       end
       arena.release(fm)               -- libère aussi le niveau
   end
   ```

   Faites les changements de niveau *avant* d'ouvrir l'arène de trame, ou tout au
   début de la trame.
3. **Une marque est une adresse du tas, pas une identité.** Deux marques prises sans
   rien allouer entre elles sont le *même nombre*.
   `arena.release(m)` ferme la marque ouverte la plus intérieure ayant cette valeur :
   libérer deux fois le même nombre les ferme donc l'une après l'autre, et une
   double libération d'une valeur qui se trouve égale à une autre marque ouverte n'est
   pas signalée. Ne comptez pas sur l'erreur « IS NOT AN OPEN MARK » pour
   attraper toutes les doubles libérations.

```mermaid
flowchart LR
    A["marque de niveau L : sommet = 5000"] --> B["données du niveau construites : sommet = 5800"]
    B --> C["marque de trame F : sommet = 5800"]
    C --> D["chaînes de la trame : sommet = 5900"]
    D --> E["libérer F : sommet = 5800"]
    E --> F["libérer L : sommet = 5000"]
```

## Le danger des références pendantes

Libérer une arène rend la mémoire *réutilisable* ; cela ne l'efface pas et
cela ne prévient personne qui détiendrait encore un pointeur vers elle. Si une valeur
créée dans l'arène est encore accessible depuis quelque chose qui survit à
l'arène, alors après la libération cette référence pointe dans une mémoire que la prochaine
allocation écrasera. Vous obtenez des nombres aberrants, de mauvaises chaînes, et
des plantages qui apparaissent loin de leur cause.

**La règle :** après une libération, rien de ce qui survit à l'arène ne doit faire référence
à une valeur créée à l'intérieur. « Survivre » désigne :

* une **variable globale** (et rappelez-vous qu'un `local` au niveau du chunk est une variable globale),
* une **table créée avant** la marque,
* une **upvalue** (une variable locale capturée) déclarée avant la marque,
* une **variable locale d'une fonction englobante** (une variable de l'appelant).

« Valeur créée à l'intérieur » désigne une table (y compris celle que renvoie
`memcard.title()`), une chaîne en RAM (tout ce qui vient de `..`, `tostring`, `string.*`) ou une
fermeture. Les nombres,
les booléens, `nil`, les chaînes littérales et les fonctions simples sont toujours sûrs.

De mauvais exemples concrets :

```lua
last_message = ""

function game_loop()
    local m = arena.mark()
    local msg = "FRAME " .. system.frames()   -- chaîne en RAM, dans l'arène
    last_message = msg                        -- MAUVAIS : une variable globale pointe dessus
    arena.release(m)
    print(8, 24, last_message)                -- lit de la mémoire libérée
end
```

```lua
enemies = {}                                  -- créée avant toute arène

function spawn()
    local m = arena.mark()
    local e = { x = 10, y = 20 }              -- table dans l'arène
    enemies[#enemies + 1] = e                 -- MAUVAIS : une table plus ancienne la garde
    arena.release(m)
end
```

```lua
function make_counter()
    local m = arena.mark()
    local n = 0
    local inc = function() n = n + 1 end      -- fermeture, dans l'arène
    arena.release(m)
    return inc                                -- MAUVAIS : renvoyée vers l'extérieur
end
```

Et les bonnes versions : garder un nombre, copier à l'extérieur ce qui compte, ou ne pas
mettre ce code dans une arène.

```lua
last_frame = 0                                -- BON : un nombre
function game_loop()
    local m = arena.mark()
    local msg = "FRAME " .. system.frames()
    last_frame = system.frames()              -- garder plutôt le nombre
    print(8, 8, msg)
    arena.release(m)
end
```

```lua
enemies = {}
for i = 1, 20 do enemies[i] = { x = 0, y = 0 } end   -- BON : avant toute arène

function spawn(x, y)
    local m = arena.mark()
    local label = "E" .. x                    -- temporaire, jamais stockée
    local e = find_free_enemy()
    e.x, e.y = x, y                           -- BON : seuls des nombres sont stockés
    arena.release(m)
end
```

```mermaid
flowchart LR
    subgraph before["avant la libération"]
        direction TB
        G1["variable globale last_message"] --> S1["chaîne en RAM à 1010 (dans l'arène)"]
    end
    subgraph after["après la libération, allocation suivante"]
        direction TB
        G2["variable globale last_message"] --> S2["adresse 1010 : contient maintenant les mots d'un autre objet"]
    end
    before --> after
```

> [!WARNING]
> Les variables locales au niveau du chunk sont des variables globales. `local last = nil` en haut d'un fichier
> est un mot global en RAM, et y stocker une valeur d'arène est la même
> erreur que de la stocker dans `_G`. Seules les variables locales déclarées *à l'intérieur d'une fonction*
> sont des emplacements de pile.

L'environnement d'exécution ne peut pas empêcher chacune de ces erreurs (voir
[ce qui est vérifié](#--gc-check)), et c'est pourquoi les motifs d'arène ci-dessus
gardent les données dans des variables locales de la fonction qui possède l'arène.

## Ce que l'environnement d'exécution protège pour vous

Deux situations seraient sinon dangereuses dans presque tous les programmes :
l'environnement d'exécution les gère donc :

**Une table plus ancienne qui grandit dans une arène (l'épinglage).** Voici du
code tout à fait ordinaire :

```lua
bullets = {}                      -- créée avant toute arène

function game_loop()
    local m = arena.mark()
    bullets[#bullets + 1] = new_bullet()   -- peut demander un bloc de tableau plus grand
    arena.release(m)
end
```

`bullets` est plus ancienne que l'arène, mais quand elle dépasse son tableau, le
*nouveau bloc, plus grand*, est alloué dans l'arène. Si la libération
le libérait, `bullets` pointerait vers des mots libérés. Les blocs qui appartiennent donc à
une table plus ancienne que l'arène la plus intérieure sont alloués via
`__malloc_owned`, qui les **épingle** : il déplace `ARENA_PIN_TOP` à la
fin du bloc, et une libération ne ramène jamais le sommet du tas en dessous.

Le prix, c'est que les *autres* déchets de l'arène situés sous le
bloc épinglé restent alloués : au plus l'équivalent d'une arène par épinglage, et
comme les tables grandissent par doublement, les épinglages sont rares (environ log2 de la taille
finale). L'épinglage reste en place pour le reste de l'exécution : le source ne fait jamais redescendre
`ARENA_PIN_TOP`. Une nouvelle clé dans la partie hachage d'une ancienne table épingle de la même façon.
Il en va de même pour les tampons à longue durée de vie de l'environnement d'exécution lui-même (la RAM émulée de PICO-8 et de
TIC-80, une carte de tuiles promue en RAM par `tilemap.set`) : ils
sont toujours épinglés.

> [!NOTE]
> Les projectiles de ce fragment restent de votre responsabilité : le
> *bloc de tableau* est protégé, mais si `new_bullet()` renvoie une table créée
> dans l'arène, la stocker dans `bullets` est une référence pendante. C'est
> l'élément qui pose problème, pas le bloc. Créez les tables de projectiles avant
> l'arène (une réserve, voir plus bas) et stockez-y des nombres.

**Les tampons de conversion des nombres en texte.** Les deux tampons de travail de 48 mots qu'utilise le
formatage des nombres sont alloués au démarrage en mode arène, et non à la première utilisation.
Sinon, presque chaque programme les créerait dans sa première arène de
trame, les épinglerait, et épinglerait avec eux tous les déchets de cette arène.

Deux autres comportements du mode arène que vous pourriez remarquer :

* **La réutilisation des blocs est suspendue tant qu'une arène est ouverte.** Un objet créé dans une
  arène doit se trouver au-dessus de la marque, sinon la libération ne le libérerait pas. Donc,
  tant que `ARENA_DEPTH > 0`, `__malloc` incrémente au lieu de parcourir les listes
  libres, et un bloc libéré dans une arène ouverte n'est pas mis dans une liste
  (la libération le libère de toute façon). Les blocs libérés sous la marque la plus extérieure
  sont réutilisés dès qu'aucune arène n'est ouverte.
* **`arena.used()` compte les mots réutilisables.** Le sommet du tas n'a pas bougé :
  les mots d'une liste libre comptent donc toujours comme utilisés.

## `--gc-check`

`--gc-check` (ou `--#gc-check`) est une option de développement, valide uniquement avec
`--gc arena` (sinon, elle est ignorée avec un avertissement). Elle fait émettre au
compilateur une vérification avant chaque écriture susceptible de créer une
référence pendante, et arrête le programme sur-le-champ avec un écran rouge :

```text
V32LUA PANIC
ARENA ERROR: A VALUE MADE IN THE OPEN ARENA
WAS STORED IN SOMETHING OLDER (--gc-check)
VALUE AT WORD:              <address of the value>
STORED INTO (0 = GLOBAL):   <address of the container, 0 for a global>
ARENA STARTS AT WORD:       <heap address where the arena the value belongs to begins>
```

**Quand exactement elle se déclenche.** La vérification a lieu **à l'exécution, quand
l'écriture s'exécute**, par une petite routine (`__arena_check_store` /
`__arena_check_global` dans `arena.s`) appelée avant chaque écriture vérifiée. Elle
ne panique que quand **toutes** ces conditions sont réunies :

1. une arène est ouverte (`arena.mark()` a été appelée et pas libérée) ;
2. la **valeur** stockée est un objet du tas dont l'adresse est au niveau ou
   au-dessus du début d'une arène ouverte, c'est-à-dire qu'elle a été allouée après l'un
   des appels à `arena.mark()` encore ouverts (la vérification parcourt toutes les
   arènes ouvertes, la plus intérieure et les extérieures ; avant `20261128-dev`, elle
   ne regardait que la plus intérieure). Les objets du tas sont les tables,
   les chaînes créées à l'exécution (une chaîne en RAM) et les fermetures. Les nombres,
   les booléens, `nil`, les chaînes littérales (elles vivent en ROM) et les fonctions
   simples (une fonction sans variable capturée) ne sont jamais des objets et
   passent toujours ;
3. le **conteneur** se trouve sous le début de l'arène à laquelle appartient la valeur
   (ou est une variable globale, qui compte toujours comme plus ancienne) : une variable globale, une cellule
   d'upvalue, ou une table dont l'*en-tête* a été alloué avant la marque de cette arène.

Une écriture dont le conteneur est lui-même créé dans la même arène (ou dans une arène plus
intérieure) passe, puisque le conteneur disparaît au plus tard en même temps que la valeur.
Les deux cas suivants sont vérifiés : une valeur de l'arène intérieure stockée dans
une table créée dans l'arène extérieure déclenche l'erreur, de même qu'une valeur d'une arène *extérieure*
stockée dans une variable globale pendant qu'une arène intérieure est ouverte (elle deviendrait pendante
quand l'arène extérieure serait libérée). Avant `20261128-dev`, le second cas
passait sans un mot, car seule l'arène la plus intérieure était examinée.

**Ce qu'elle vérifie** (chacun de ces cas appelle la vérification avant d'écrire) :

* les écritures dans des variables globales (c'est la *valeur* qui est vérifiée ; stocker `nil` ou un nombre
  dans une variable globale est toujours permis),
* les écritures dans des upvalues (variables locales capturées),
* toute écriture dans une table : `t[k] = v`, `t.k = v`, les constructeurs, `rawset`,
  `table.insert`, le `add()` de PICO-8 ; la valeur **et la clé**
  (`T[k] = 1` avec une chaîne d'arène `k` déclenche l'erreur),
* `setmetatable` (la métatable).

**Ce qu'elle ne vérifie pas :**

* les variables locales ordinaires : une écriture dans une variable locale n'est jamais vérifiée, si bien qu'une
  valeur d'arène renvoyée par une fonction, ou passée dans une variable locale de l'appelant,
  n'est pas vue (c'est au programme de cesser de l'utiliser après la
  libération) ;
* les valeurs d'arène transmises au C via la FFI (prévu : une marque `retains`),
* tout ce qui est écrit en assembleur en ligne.

Quinze petits programmes ont été compilés avec `--gc arena --gc-check` et exécutés
dans v32sim pour confirmer la liste. Ceux qui se sont arrêtés sur l'écran rouge :
une chaîne d'arène stockée dans une variable globale ; une fermeture d'arène stockée dans une
variable globale ; une chaîne d'arène stockée via une upvalue ; une table d'arène stockée
dans une table créée avant la marque (`T.x = {}`) ; une chaîne d'arène utilisée comme
**clé** dans une table plus ancienne ; `table.insert(T, {})` dans une table plus ancienne ;
`setmetatable(T, {})` avec une métatable créée dans l'arène ; une chaîne
d'arène placée dans une table créée dans une arène *extérieure* pendant qu'une arène intérieure est ouverte ;
et une table d'une arène *extérieure* stockée dans une variable globale pendant qu'une arène intérieure est
ouverte (celle qui passait silencieusement avant `20261128-dev`).
Ceux qui ont tourné sans s'arrêter : un nombre, `nil`, une chaîne littérale ou une
fonction sans capture stockés dans une table plus ancienne ou une variable globale ; une écriture
sans arène ouverte ; une écriture après le `arena.release` ; une valeur stockée dans
une table créée dans la même arène ; et une chaîne d'arène renvoyée par une
fonction dans une variable locale de son appelant.

Utilisez-la ainsi : compilez votre version normale, puis une version de développement
avec `--gc arena --gc-check`, et jouez-la jusqu'au bout. Une violation s'arrête à
l'écriture, pas à la lecture ultérieure de mémoire libérée : l'écran désigne donc
la ligne responsable. Elle coûte un appel à chacune de ces écritures (environ 9 %
de cycles en plus dans une cartouche PICO-8 grosse utilisatrice de tables, selon la documentation
amont) : ne livrez donc pas avec.

[`examples/ch13-arenas/escape_demo.lua`](examples/ch13-arenas/escape_demo.lua)
contient volontairement le premier mauvais exemple ci-dessus :

```sh
v32lua --no-build-scripts --gc-check -o escape_demo.asm escape_demo.lua
```

construit une cartouche dont la première trame s'arrête à l'écriture `last_message = msg`
avec l'écran ci-dessus. Sans `--gc-check`, la même cartouche tourne et
affiche ce qui se trouve par hasard dans les mots libérés.

> [!IMPORTANT]
> `--gc-check` est strict par conception : il signale une valeur créée dans une
> arène ouverte et stockée dans une variable globale *même si vous videz de nouveau la
> variable globale avant la libération*. C'est pourquoi le motif du niveau ci-dessus
> garde ses données dans des variables locales plutôt que dans une variable globale `enemies` remise
> à `nil` avant la libération : cette version déclencherait la vérification à
> l'affectation. Un motif qui ne peut pas passer `--gc-check` est un motif
> que vous ne pouvez pas vérifier : préférez donc la forme qui passe.

## Le ramasse-miettes : `--gc marksweep`

`--gc marksweep` (ou `--#gc marksweep`) donne à v32lua ce qu'a le Lua
ordinaire : les chaînes, les tables et les fermetures auxquelles plus rien ne fait référence sont
libérées, et le programme ne change pas. C'est une nouveauté de v32lua `20261213-dev`,
et cela fonctionne dans tous les modes d'API.

[`examples/ch13-arenas/gc_demo.lua`](examples/ch13-arenas/gc_demo.lua)
produit délibérément des déchets : une nouvelle table et plusieurs chaînes à chaque trame,
sans marque ni libération.

<details>
<summary>gc_demo.lua</summary>

```lua
--#title "Ch13: the garbage collector"
--#gc marksweep

-- Des déchets à chaque trame, comme dans frame_arena.lua, mais sans arena.mark() ni
-- arena.release() : le ramasse-miettes trouve de lui-même les chaînes et les tables mortes
-- et les libère à la fin d'une trame.

frames  = 0
trail   = {}            -- données vivantes : accessibles depuis une variable globale, donc conservées
last_kb = 0
runs    = 0             -- collectes observées jusqu'ici

function init()
    for i = 1, 60 do trail[i] = { x = 0, y = 0 } end
end

function game_loop()
    frames = frames + 1
    ioports.gpu.clear("black")

    -- des déchets voulus : une nouvelle table à chaque trame en remplace une ancienne ...
    trail[frames % 60 + 1] = { x = frames * 3 % 640, y = 120 + frames % 100 }
    for i = 1, #trail do
        local p = trail[i]
        rectfill(p.x, p.y, p.x + 4, p.y + 4, rgba(255, 200, 80))
    end

    -- ... et chaque ".." crée une nouvelle chaîne
    local kb = collectgarbage("count")           -- tas utilisé, en Ko
    if kb < last_kb then runs = runs + 1 end     -- il a diminué : le ramasse-miettes est passé
    last_kb = kb
    print(8,  8, "FRAME " .. frames)
    print(8, 28, "HEAP KB " .. math.floor(kb))
    print(8, 48, "COLLECTIONS " .. runs)
end
```

</details>

Dans le mode par défaut, ce programme perdrait près de 60 mots par trame pour
toujours. Ici, le tas se remplit pendant un moment, puis il est nettoyé.

### Quand il s'exécute

* **À la fin d'une trame** (après `game_loop()`, dans `system.wait()`,
  après `_update`/`_draw` ou `TIC()`), une fois que le programme a alloué depuis la dernière collecte
  autant de mots qu'il en restait d'utilisés après celle-ci, et
  au moins 65 536 mots. Un programme qui alloue peu est collecté
  rarement : `gc_demo.lua` environ toutes les 940 trames, soit toutes les 16 secondes.
* **Quand une allocation ne trouve pas de place.** Une collecte, puis
  l'allocation est retentée. C'est seulement si elle échoue aussi que l'écran rouge de
  [manque de mémoire](#manquer-de-mémoire) apparaît.
* **Quand vous le demandez**, avec `collectgarbage()`.

### `collectgarbage`

| Appel | Effet |
| --- | --- |
| `collectgarbage()`, `collectgarbage("collect")` | une collecte complète maintenant ; renvoie 0 |
| `collectgarbage("count")` | tas utilisé, en Ko de 1 024 octets (256 mots) ; les blocs libres ne comptent pas. Un nombre avec une partie fractionnaire, ou des Ko entiers en [mode entier](16-advanced-features.fr.md#mode-entier---int) |
| `collectgarbage("step")` | aussi une collecte complète ; renvoie `true` |
| `collectgarbage("stop")` | plus de collectes en fin de trame (une allocation qui ne trouve pas de place collecte quand même) |
| `collectgarbage("restart")` | de nouveau des collectes en fin de trame |
| `collectgarbage("isrunning")` | `false` après `"stop"`, sinon `true` |

L'option doit être une chaîne littérale, et les autres options de Lua
(`"incremental"`, `"generational"`, `"setpause"`, ...) sont des erreurs de compilation.
Sans le ramasse-miettes, l'appel lui-même en est une :

```text
[Semantic Error] on line 1: collectgarbage() needs the collector: compile with --gc marksweep or add a --#gc marksweep hint
```

### Comment il fonctionne

Le ramasse-miettes **marque** puis **balaie**. Le marquage part des *racines*,
qui sont tous les mots fixes de la RAM sous le tas (vos variables globales, les
mots propres de l'environnement d'exécution) et toute la pile (les variables locales, et les registres,
qu'il empile d'abord). Un mot qui ressemble à une référence vers un bloc du tas
marque ce bloc, et les mots d'un bloc marqué sont examinés de la
même façon. Le balayage parcourt ensuite le tas une fois : les suites de blocs non marqués
deviennent des blocs libres que les allocations suivantes réutilisent, et une suite tout en haut
fait redescendre le sommet du tas.

Trois conséquences en découlent :

* **Rien ne bouge.** Une table garde son adresse toute sa vie : les références
  restent donc valides.
* **Il est conservateur.** Il ne sait pas quels mots sont des références : un
  mot qui ressemble par hasard à l'adresse d'un bloc garde ce bloc
  en vie. Cela peut conserver quelques déchets ; cela ne libère jamais quelque chose d'utilisé.
* **Chaque bloc a un en-tête de 2 mots** dans ce mode, dont le ramasse-miettes
  a besoin pour parcourir le tas. Une table vide prend 7 mots au lieu de 5. Le
  tas commence au mot 256 ou plus haut.

### Ce que coûte une collecte

Cela dépend des données **vivantes** bien plus que des déchets. Mesuré dans
v32sim avec `collectgarbage()` dans un programme de test, non optimisé :

| Données vivantes | Mode flottant | Mode entier (`--int`) |
| --- | --- | --- |
| presque rien | 9 100 cycles | 10 700 cycles |
| 10 000 petits nombres dans 50 tableaux (52 Ko) | 348 000 cycles, 1,4 trame | 107 000 cycles, 0,4 trame |
| 500 tables `{x, y, on}` (60 Ko) | 429 000 cycles, 1,7 trame | 350 000 cycles, 1,4 trame |

Dans `gc_demo.lua`, une trame ordinaire prend environ 21 000 cycles et une trame
avec une collecte au plus 162 000 : aucune trame n'est donc en retard. Avec les données
vivantes des deux dernières lignes, une collecte en mode flottant fait sauter au jeu
une trame ou deux.

La grande différence de la deuxième ligne vient d'un raccourci du mode entier, nouveau dans
v32lua `20261215-dev` : un bloc est examiné huit mots à la fois, et un
groupe dont le plus grand mot est trop petit pour être une référence est sauté. Une carte
de tuiles, ou tout autre tableau de nombres, est parcourue rapidement. Les tables à clés
de type chaîne contiennent des références à examiner : elles y gagnent donc bien moins. En mode
flottant, les bits d'un nombre peuvent être aussi grands que ceux d'une référence : rien ne peut
donc être sauté.

### Choisir le moment

Pour tenir une pause à l'écart de l'action, désactivez les collectes de fin de trame
pendant les moments qui comptent et collectez là où personne ne remarque une trame en retard :

```lua
--#gc marksweep

function play_level(n)
    collectgarbage("stop")
    run_level(n)                  -- la boucle de trames propre au niveau
    collectgarbage("restart")
    collectgarbage()              -- entre deux écrans
end
```

Tant que les collectes sont arrêtées, les déchets s'accumulent. Il y a de la place pour
des millions de mots, et si elle vient à manquer, l'allocateur collecte de toute façon.

Les habitudes des sections suivantes restent payantes. Moins de déchets, c'est moins de
collectes, et moins de données vivantes, ce sont des collectes plus courtes.

### Ce qui ne se combine pas

* **Les arènes.** `--gc` prend un seul mode : `arena.*` est une erreur de compilation avec
  `marksweep`.
* **`--gc-check`** appartient aux arènes et est ignoré ici, avec un avertissement.
* **`--gc-stress`** est une option pour tester le ramasse-miettes lui-même : avec
  `--gc marksweep`, il collecte avant *chaque* allocation. C'est extrêmement
  lent. Sans `marksweep`, elle est ignorée, avec un avertissement.

## Mesurer le tas

Vous n'avez pas à deviner combien une trame alloue.

**Depuis l'intérieur du programme.** `arena.used()` (en mode arène seulement) donne le tas
utilisé. Affichez-le avant et après un morceau de code, ou comparez-le
à une référence prise dans `init()`, comme le fait `frame_arena.lua`. Avec le
ramasse-miettes, `collectgarbage("count")` donne le tas utilisé en Ko. Dans le
mode par défaut, il n'y a pas de `arena.used()`, mais un programme peut tout de même lire le
sommet du tas de façon limitée, en lisant le mot 0 de la RAM avec de l'assembleur en ligne
(voir le [chapitre 16](16-advanced-features.fr.md#assembleur-en-ligne)) ; `v32sim`
(ci-dessous) est le meilleur outil.

**Depuis l'extérieur, avec v32sim.** `v32sim` 20261124-dev et les versions suivantes peuvent surveiller
le tas d'une cartouche v32lua pendant son exécution :

```sh
v32sim --heap=obj/game.asm bin/game.v32                  # s'arrête à son invite
v32sim -r -q --fast --max-frames=420 --heap=obj/game.asm bin/game.v32   # sans surveillance
v32orun --heap -a obj/game.asm obj/game.vbin             # sans affichage, sans BIOS
```

(`-r` lance l'exécution sans s'arrêter, `-q` la rend silencieuse, `--max-frames` y met fin ; les
trois formes ont été exécutées sur une cartouche de scroller. `--heap` sans `=FILE`
a aussi fonctionné ici, en trouvant `obj/scroller.asm` à partir de `bin/scroller.v32`. Les
numéros de trame diffèrent : `v32sim` compte aussi les trames du BIOS, si bien que la première
trame de la cartouche est vers F250 avec StandardBios, alors que `v32orun`
commence à F0.)

Il affiche une ligne à la fin de chaque trame et un résumé quand l'exécution
se termine :

```text
HEAP F263 ptr=0x00000389 used=780 peak=790 free=56 blocks=3
HEAP F263 ptr=0x0000010E used=122 peak=122 free=0 blocks=0 floor=0x00000101 pin=0x00000000 depth=2 stack=0x000000F4,0x00000101
HEAP PEAK used=790 ptr=0x... frame=263
HEAP END ptr=0x... used=780 peak=790 free=56 blocks=3 frame=263
```

Une sortie réelle d'une version antérieure, plus simple, de l'exemple de scroller (avant
qu'il ne devienne Starfall : les nombres diffèrent donc de ceux d'une exécution du programme actuel)
à la fin d'une exécution de 420 trames :

```text
HEAP END ptr=0x0000031F used=531 peak=531 free=73 blocks=11 frame=420 floor=0x00000000 pin=0x00000000 depth=0 stack=-
```

* `used` est le sommet du tas moins `HEAP_START` ; `free` et `blocks` totalisent
  les listes libres (des blocs dépassés en attente de réutilisation) : `used - free`
  est donc la mémoire réellement utilisée.
* Un `used - free` qui **grimpe trame après trame** est une fuite.
* Avec `--gc arena`, la ligne affiche aussi `floor` (la marque ouverte la plus intérieure),
  `pin` (le sommet des épinglages), `depth` (les marques ouvertes) et `stack` (leurs valeurs).
  Un `depth` supérieur à zéro à une frontière de trame signale une arène qui n'a jamais été
  libérée ; un `pin` qui ne cesse de monter signale qu'une table plus ancienne continue de grandir
  dans une arène.
* `peak` vous indique de combien de tas un niveau ou un menu a besoin.

Avec `--gc marksweep`, lisez `used - free`, pas `used`. Voici les lignes de
`gc_demo.lua` autour de sa première collecte :

```text
HEAP F931 ptr=0x000100A6 used=65446 peak=65446 free=2 blocks=1
HEAP F932 ptr=0x000100EB used=65515 peak=65515 free=63614 blocks=64
HEAP F933 ptr=0x000100EB used=65515 peak=65515 free=63549 blocks=63
```

La collecte de la fin de la trame 932 a libéré 63 612 mots, et `used - free`
est tombé de 65 444 à 1 901. `used` n'a pas bougé, car un bloc vivant se trouve
près du sommet du tas et le ramasse-miettes ne déplace rien. À partir de là, les nouveaux
objets vont dans les blocs libres. `used` inclut les en-têtes de bloc de 2 mots. Une
fuite dans ce mode, c'est un `used - free` plus élevé après chaque collecte
qu'après la précédente.

> [!TIP]
> Pour trouver **quelle ligne** alloue, arrêtez le programme quand le sommet du tas (le mot 0 de la RAM) dépasse une valeur et demandez une trace de la pile d'appels (*backtrace*) : le [chapitre 16 du tutoriel de v32sim](../v32sim/16-language-aids-and-traces.fr.md#qui-la-alloué-) le fait pas à pas, et montre les valeurs Lua en mémoire avec `-L lua`. Il faut v32lua `20261204-dev` ou une version ultérieure pour que la trace nomme la bonne ligne.

> [!TIP]
> Surveillez aussi le temps. `system.cycles()` lu juste avant `system.wait()`
> montre quelle part des 250 000 cycles la trame a utilisée. Un code qui alloue beaucoup
> est un code lent, et un tas stable va généralement de pair avec une trame peu coûteuse.

## Les stratégies qui gardent le tas stable

Les arènes et le ramasse-miettes sont des filets de sécurité. La meilleure gestion de la mémoire, c'est
de ne pas allouer.

**Préallouez dans `init()`.** Construisez une fois, avant la première trame, chaque table dont le jeu
aura jamais besoin. Une table `bullets` de 32 emplacements préparés
coûte 32 x 23 mots une fois ; en créer une par tir coûte 23 mots *par tir*,
pour toujours (dans le mode par défaut).

**Utilisez des réserves d'objets.** Gardez des indicateurs `on` et recyclez les emplacements au lieu de
créer et de jeter des tables.
[`examples/ch13-arenas/pool_demo.lua`](examples/ch13-arenas/pool_demo.lua)
est un programme complet : il construit 32 tables de projectiles dans `init()` et
n'y écrit ensuite que des nombres. Il utilise le mode de tas par défaut et
n'alloue rien par trame.

<details>
<summary>pool_demo.lua</summary>

```lua
--#title "Ch13: object pool, no allocation per frame"

-- Mode de tas par défaut (--gc none) : rien n'est jamais libéré, si bien que le jeu
-- alloue tout ce dont il a besoin UNE FOIS, dans init(), et le réutilise.

MAX_BULLETS = 32
bullets  = {}         -- la réserve : MAX_BULLETS tables créées une fois, dans init()
n_active = 0
score    = 0
cool     = 0

function init()
    for i = 1, MAX_BULLETS do
        bullets[i] = { x = 0, y = 0, dy = 0, on = false }
    end
    ioports.gpu.clear("black")
end

-- prendre un emplacement libre ; aucune table n'est créée
function spawn(x, y)
    for i = 1, MAX_BULLETS do
        local b = bullets[i]
        if not b.on then
            b.x, b.y, b.dy, b.on = x, y, -4, true
            n_active = n_active + 1
            return
        end
    end                       -- réserve pleine : le tir est simplement abandonné
end

function game_loop()
    ioports.gpu.clear("black")

    if cool > 0 then cool = cool - 1 end
    if btn(5) and cool == 0 then
        spawn(320, 340)
        cool = 6
    end

    for i = 1, MAX_BULLETS do
        local b = bullets[i]
        if b.on then
            b.y = b.y + b.dy
            if b.y < 0 then
                b.on = false              -- le « libérer » : il suffit d'effacer l'indicateur
                n_active = n_active - 1
                score = score + 1
            else
                rectfill(b.x, b.y, b.x + 3, b.y + 8, rgba(255, 255, 0))
            end
        end
    end

    -- Deux appels à print() au lieu de "SCORE " .. score : print() dessine un
    -- nombre au moyen d'un tampon partagé, alors que ".." construit une nouvelle chaîne
    -- qui resterait sur le tas pour toujours.
    print(8, 8, "SCORE")
    print(72, 8, score)
    print(8, 24, "BULLETS")
    print(72, 24, n_active)
end
```

</details>

**Réutilisez les tables.** Si vous avez besoin d'une liste de travail à chaque trame, gardez-en une et
videz-la :

```lua
scratch = {}
function clear_list(t)
    for i = #t, 1, -1 do t[i] = nil end
end
```

**Ne construisez pas de chaînes à chaque trame.** Utilisez des littéraux en ROM pour les états et
les libellés, dessinez les nombres avec leur propre appel à `print`, et gardez des codes numériques
plutôt que des noms. Si vous devez formater du texte, construisez-le quand la valeur
*change*, pas à chaque trame, et stockez-le avant toute arène (ou adoptez le
motif de l'arène de trame).

**Méfiez-vous de `s = s .. c` dans une boucle.** Chaque pas alloue une nouvelle chaîne, plus longue,
et laisse l'ancienne derrière lui : le coût est donc quadratique (la
feuille de route amont mentionne un jeu qui remplissait le tas en une centaine de secondes
en décodant ses niveaux de cette façon). Rassemblez les morceaux dans une table et joignez-les une fois avec `table.concat`,
ou faites le travail dans une arène.

**Préférez les clés numériques et les tables petites et plates.** `enemies[i].x` pour un
entier `i` lit directement le bloc de tableau. Une table à clés de type chaîne coûte
un bloc de hachage (18 mots pour les quatre premières clés, 34 pour jusqu'à huit, et
ainsi de suite) ; une table de 9 champs coûte 5 + 66 mots. Des tableaux de nombres pour
des données qui seraient sinon de petites tables (une « structure de tableaux » : `ex[i]`,
`ey[i]`, `ealive[i]`) n'allouent que trois blocs de tableau, quel que soit le nombre
d'ennemis.

**Dimensionnez les tables une fois.** Une table agrandie élément par élément passe par
les capacités 8, 16, 32 ... Les blocs qu'elle dépasse sont recyclés, mais il
est moins coûteux de la créer à sa taille finale (remplir `t[1..n]` dans l'ordre dans
`init()`).

**Évitez de créer des fermetures dans le code critique.** Un littéral de fonction qui
capture une variable locale coûte un enregistrement (2 + n mots) et une boîte d'un mot pour chaque
variable locale capturée, *chaque fois qu'il est évalué*. Préférez les fonctions nommées et
passez l'état en paramètres ; une fonction qui ne capture rien est une fonction simple
et ne coûte rien.

**Lisez une seule fois ce qui est lourd.** `memcard.title()` et `memcard.load_table()`
renvoient une nouvelle table à chaque fois.

**Utilisez des arènes pour ce qui reste.** Une fois les boucles critiques débarrassées de toute allocation,
enveloppez ce qui reste (écrans de menu, mise en place des niveaux, rendu de texte) dans des arènes.
Avec `--gc-check` pendant le développement, c'est un très petit prix pour
un jeu qui peut tourner pendant des heures. Là où les durées de vie sont trop enchevêtrées pour une
arène, `--gc marksweep` fait le travail, au prix d'une pause.

## Aide-mémoire

| Question | Réponse |
| --- | --- |
| Quelle est la taille de la RAM ? | 4 194 304 mots. Le tas commence à `HEAP_START` (environ 150 à 170 mots dans un petit programme) et croît vers le haut ; la pile commence en haut et croît vers le bas. |
| Que coûte une allocation ? | Table vide 5 mots ; bloc de tableau 8 mots et plus ; bloc de hachage 18 mots et plus ; chaîne = longueur + 1 mots ; fermeture 2 + mots capturés. |
| Quels modes de tas existent ? | `--gc none` (par défaut), `arena`, `marksweep` ; l'indication est `--#gc MODE`. |
| Le mode par défaut libère-t-il jamais quelque chose ? | Seulement les blocs qu'une table qui grandit a dépassés (et les fins inutilisées des textes de nombres). Les tables, chaînes et fermetures mortes restent. |
| Y a-t-il un ramasse-miettes ? | Oui, optionnel : `--gc marksweep`. Marquage et balayage, conservateur, rien ne bouge. |
| Quand collecte-t-il ? | À la fin d'une trame après suffisamment d'allocations (65 536 mots au moins), quand la mémoire vient à manquer, et sur `collectgarbage()`. |
| Que coûte une collecte ? | Cela croît avec les données vivantes : 9 000 cycles pour presque rien, 1,4 à 1,7 trame pour 50 à 60 Ko en mode flottant. `--int` est plus rapide, surtout pour les tableaux de nombres. |
| Comment obtenir les arènes ? | `--gc arena` ou `--#gc arena`. |
| Nombre maximal de marques ouvertes ? | 16. |
| Qu'est-ce qu'une marque ? | Le sommet du tas, sous forme de simple nombre. |
| Qu'est-ce qui ne doit pas franchir une libération ? | Une référence depuis une variable globale, une table plus ancienne, une upvalue plus ancienne ou une variable locale d'une fonction englobante vers une valeur créée dans l'arène. |
| Comment trouver les violations ? | `--gc-check` (versions de développement seulement). |
| Comment mesurer ? | `arena.used()` ou `collectgarbage("count")` dans le programme ; `v32sim --heap` à l'extérieur. |
| Qu'est-ce qui est protégé automatiquement ? | Une table plus ancienne qui grandit dans une arène (l'épinglage), et les tampons à longue durée de vie de l'environnement d'exécution lui-même. |

---

← [12. Tutoriel : un scroller](12-tutorial-scroller.fr.md) · [Index](README.fr.md) · [14. Cartes de tuiles et sauvegardes](14-tilemaps-and-saves.fr.md) →
