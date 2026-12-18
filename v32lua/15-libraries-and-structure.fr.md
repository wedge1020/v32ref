[English](15-libraries-and-structure.md) | [Español](15-libraries-and-structure.es.md) | **Français**

# 15. Bibliothèques et structure de projet

Un premier jeu tient dans un seul fichier. Le deuxième, non. Ce chapitre
explique comment dépasser ce stade avec v32lua : répartir un programme sur plusieurs
fichiers avec `--#include`, ce que vous apportent les fichiers de bibliothèque fournis avec le compilateur,
comment structurer un jeu plus gros, et jusqu'où vous mèneront les fonctionnalités
orientées objet (les métatables) et ce qu'elles coûtent.

Le fil conducteur, c'est que v32lua compile **un seul programme, dans un seul
espace de noms, à l'avance**. Il n'y a pas de chargeur de modules, pas de `require`, et
pas de système de fichiers sur la console. Tout ce que vous apprendrez ici en
découle.

## Sommaire

- [`--#include`](#--include)
- [Les portages de la bibliothèque standard](#les-portages-de-la-bibliothèque-standard)
- [Organiser un jeu en plusieurs fichiers](#organiser-un-jeu-en-plusieurs-fichiers)
- [Des motifs de modules sans `require`](#des-motifs-de-modules-sans-require)
- [Nommage et variables globales](#nommage-et-variables-globales)
- [Métatables et motifs orientés objet](#métatables-et-motifs-orientés-objet)
- [Un exemple détaillé : un petit jeu de tir](#un-exemple-complet--un-petit-jeu-de-tir)
- [Étude de cas : la démo Breakout](#étude-de-cas--la-démo-breakout)

## `--#include`

```lua
--#include "src/physics.lua"
--#include "src/entities.lua"
```

`--#include "file.lua"` est une **insertion textuelle** à la compilation, un peu comme
le `#include` du C. Avant que l'analyseur lexical du compilateur ne voie quoi que ce soit, une
passe de prétraitement remplace la ligne de la directive par le contenu du
fichier nommé. Le résultat est exactement le programme que vous auriez écrit dans
un seul fichier. (La directive s'écrit comme un commentaire Lua : un éditeur qui
connaît Lua ne s'en plaint donc pas.)

Ce que cela implique :

* Le texte inclus est placé au **niveau supérieur du chunk**, et non
  enveloppé dans un `do ... end` ou une fonction. Un `local` de niveau supérieur dans un
  fichier inclus est donc identique à un `local` dans le fichier d'entrée : il est
  promu en variable globale (voir [Nommage et variables globales](#nommage-et-variables-globales)).
* Les instructions de niveau supérieur s'exécutent **dans l'ordre du source** au démarrage, avant
  `init()` et la boucle de jeu. L'ordre des inclusions est donc l'ordre dans lequel s'exécute votre
  code de niveau supérieur. Un fichier ne peut utiliser au chargement que ce qu'une inclusion
  *antérieure* a défini ; les *corps* de fonctions peuvent appeler tout ce qui est défini
  n'importe où, car ils s'exécutent plus tard.
* Chaque fichier résolu est inclus **au plus une fois** dans toute
  l'expansion : deux fichiers qui incluent tous deux une même fonction utilitaire partagée ne la
  dupliquent donc pas. Une inclusion circulaire est détectée et signalée
  (`Circular --#include: ... includes itself, directly or
  indirectly`).
* Les indications `--#texture`, `--#sound` et `--#tilemap` placées dans un fichier
  inclus obtiennent les bons identifiants de ressources et le bon ordre dans le XML, mais les garder dans le
  fichier d'entrée est plus lisible.
* Les erreurs de compilation dans un fichier inclus indiquent le nom et la
  ligne de ce fichier, pas la ligne dans le texte fusionné.
* Deux fichiers inclus qui déclarent chacun un `local` de niveau supérieur du même
  nom partagent une seule variable globale, exactement comme dans l'équivalent en un seul fichier.

### Où le compilateur cherche

Relativement à la chaîne de l'inclusion, un fichier est cherché dans cet ordre :

1. le répertoire du fichier qui contient le `--#include` ;
2. le répertoire de travail courant du compilateur ;
3. chaque répertoire de la variable d'environnement `V32LUA_INCLUDE`, si elle est définie
   (séparés par des deux-points ; par des points-virgules sous Windows) ;
4. le répertoire de bibliothèque intégré
   `/usr/local/Vircon32/v32tools/include/v32lua` (la valeur par défaut pour une
   compilation de type Unix ; `make sysinstall` et `cmake --install` y copient
   `lib/*.lua`, et l'installateur Windows utilise
   `...\v32tools\include\v32lua`) ;
5. les répertoires **à côté de l'exécutable du compilateur** : `include/v32lua` et
   `../Vircon32/v32tools/include/v32lua`. C'est ainsi qu'un zip de version publiée, ou
   une installation sous un autre préfixe, trouve sa propre bibliothèque.

Un chemin absolu est utilisé tel qu'il est écrit. Si un fichier n'est trouvé nulle part,
l'erreur liste ce qui a été parcouru :

```text
--#include: could not find 'video.lua' (referenced from 'shooter.lua').
Searched: the including file's directory, the current directory, the
V32LUA_INCLUDE environment variable, "/usr/local/Vircon32/v32tools/include/v32lua"
and the library directories next to the compiler
```

Les chemins sont résolus à partir du fichier *qui inclut* : un fichier de `src/` qui
inclut un fichier voisin écrit simplement le nom de ce voisin, tandis que le fichier d'entrée
écrit `src/name.lua`.

> [!TIP]
> Si vous compilez depuis une copie de travail sans installer, faites pointer
> `V32LUA_INCLUDE` vers le dossier `lib/` du dépôt :
> `V32LUA_INCLUDE=/path/to/v32lua/lib v32lua ...`. Ensuite,
> `--#include "string.lua"` fonctionne depuis n'importe quel projet.

## Les portages de la bibliothèque standard

Le dossier `lib/` du dépôt v32lua contient sept fichiers Lua, écrits
pour `--#include`, qui portent vers v32lua des morceaux de la **bibliothèque standard C
de Vircon32** (`audio.h`, `math.h`, `memcard.h`, `misc.h`, `string.h`,
`time.h`, `video.h`). La plupart de ce qu'ils couvrent existe déjà dans
v32lua sous des noms à la manière de Lua : ils servent donc surtout si vous portez du code C
ou si vous aimez les noms du C. N'incluez que ce que vous utilisez ; chaque fonction
incluse est compilée dans votre cartouche.

| Fichier | Ce que vous obtenez | Remarques |
| --- | --- | --- |
| `audio.lua` | `select_sound`, `select_channel`, `set_sound_loop`, `set_sound_loop_start/_end`, `set_channel_volume/_speed/_position/_loop`, `assign_channel_sound`, `get_channel_speed/_position/_state`, `play_channel`, `pause_channel`, `stop_channel`, `pause_all_channels`, `stop_all_channels`, `resume_all_channels`, `play_sound`, `play_sound_in_channel`, `set_global_volume`, `get_global_volume` ; les constantes `sound_channels`, `channel_stopped`, `channel_paused`, `channel_playing`. | De fines enveloppes autour de `ioports.spu.*`. Un complément à `music.*` / `sfx.*`, pas un remplacement : utilisez-les pour un contrôle brut canal par canal. Respectez les règles d'ordre du SPU que détaille l'en-tête du fichier (un son ne peut être assigné qu'à un canal arrêté ; réglez la boucle et la position *après* `play_channel`). |
| `math.lua` | `fmod`, `min`, `max`, `abs`, `fmin`, `fmax`, `fabs`, `floor`, `ceil`, `sin`, `cos`, `tan`, `asin`, `acos`, `atan2`, `sqrt`, `pow`, `exp`, `log` ; les constantes `INT_MIN`, `INT_MAX`. | De simples relais vers `math.*`. Il définit des **variables globales nommées `min`, `max`, `abs`, `floor` ...** : ne définissez donc pas vos propres variables sous ces noms. Il n'y a délibérément pas de `round`. |
| `memcard.lua` | `card_is_connected`, `card_read_data`, `card_write_data`, `card_read_signature`, `card_write_signature`, `card_signature_matches`, `card_is_empty` ; la constante `SIGNATURE_WORDS = 20`. | Des fonctions utilitaires pour la carte, à la manière du C, au-dessus de `memcard.load/save`. Les tables sont indexées à partir de 0 ici, pour refléter l'arithmétique de pointeurs du C. La signature est stockée dans les positions de données 0 à 19 (et non dans les mots de titre de la carte, comme le fait la bibliothèque C) : une carte écrite ainsi n'est donc **pas** compatible octet pour octet avec une version C du même jeu. Voir le [chapitre 14](14-tilemaps-and-saves.fr.md#la-carte-mémoire). |
| `misc.lua` | `rand`, `srand` ; les bouchons `memset`, `memcpy`, `memcmp`, `malloc`, `calloc`, `realloc`, `free`. | `rand()` renvoie le registre **brut** de 32 bits du générateur aléatoire (sans plage), contrairement à `math.random`. Les fonctions de mémoire n'ont pas d'équivalent fidèle dans v32lua (pas de pointeurs) ; ce sont des bouchons qui affichent `NOT IMPLEMENTED` en haut à gauche, si bien que le code porté compile quand même et que le manque est visible. |
| `string.lua` | Tests et conversions de caractères sur des *codes* de caractère : `isdigit`, `isxdigit`, `isalpha`, `isascii`, `isalphanum`, `islower`, `isupper`, `isspace`, `tolower`, `toupper` ; les fonctions de chaîne `strlen`, `strcmp`, `strncmp`, `strcpy`, `strncpy`, `strcat`, `strncat` ; `itoa`, `ftoa`. | De l'arithmétique pure, aucun appel à l'environnement d'exécution. `itoa` et `ftoa` renvoient une chaîne au lieu de remplir un tampon. Elles allouent ; voir le [chapitre 13](13-memory-and-arenas.fr.md). |
| `time.lua` | `get_cycle_counter`, `get_frame_counter`, `get_date`, `get_time`, `end_frame`, `translate_date`, `translate_time`, `sleep(frames)` ; les constantes `frames_per_second`, `frame_time`. | `translate_date` et `translate_time` renvoient une *nouvelle table* (`{year, month, day}` et `{hours, minutes, seconds}`) : tenez-les à l'écart du code exécuté à chaque trame. `system.date()` et `system.time()` sont intégrées et renvoient directement les valeurs. |
| `video.lua` | `select_texture`, `select_region`, `define_region`, `define_region_topleft`, `define_region_center`, `define_region_matrix` ; les constantes de mode de mélange `VIRCON32_BLEND_ALPHA/_ADD/_SUBTRACT`. | Elles se compilent en les mêmes écritures de ports que vous écririez à la main. `define_region_matrix` définit en un appel toute une grille de régions de même taille ; c'est la seule fonction utilitaire véritablement nouvelle : `define_region_matrix(1, 0, 0, 15, 15, 0, 0, 4, 1, 0)` crée quatre régions de 16 x 16 d'identifiants 1 à 4 à partir d'une planche d'une seule ligne. |

Quelques avertissements qui valent pour tout le dossier :

* Les fichiers sont **riches en variables globales par conception** : chaque fonction est une variable globale,
  et certains noms (`min`, `max`, `abs`, `floor`, `rand`, `strlen`,
  `sleep`) sont des mots courants. Si vous définissez aussi votre propre fonction sous
  l'un de ces noms, c'est la dernière définie qui l'emporte, et v32lua ne vous
  avertit pas.
* Les commentaires d'en-tête de `lib/time.lua` disaient autrefois que v32lua n'a « pas
  d'opérateurs bit à bit », ce qui n'a jamais été vrai du compilateur (il a
  `& | ~ << >>`) ; 20261128-dev a corrigé le commentaire. Le code des
  fichiers n'était pas concerné.
* Les sept fichiers compilent ensemble sans erreur (vérifié au moment de
  l'écriture), mais chaque fonction incluse est compilée. N'incluez que
  ce que vous utilisez.

## Organiser un jeu en plusieurs fichiers

Une organisation qui passe à l'échelle (et que la démo Breakout utilise) :

```text
mygame/
  mygame.lua          the entry file: hints, includes, init(), game_loop()
  src/
    constants.lua     every number and region id, UPPER_CASE
    state.lua         global game state and state transitions
    graphics.lua      region setup, drawing helpers
    ...               one file per area: player, enemies, level, ui
  levels/
    level1.csv        data for --#tilemap
  assets/
    sprites.png
  Makefile or Make.sh
```

Les conventions qui rendent cela confortable :

1. **Le fichier d'entrée ne fait que relier les choses.** Mettez les indications `--#`, puis les
   inclusions dans l'ordre des dépendances, puis `init()` et `game_loop()`. Quelqu'un
   qui le lit devrait voir toute la forme du programme sur un seul écran.
2. **Les constantes d'abord.** `constants.lua` est inclus en premier pour que tous les autres
   fichiers puissent utiliser les noms, même au chargement.
3. **Les données avant le code qui en a besoin, les fonctions dans n'importe quel ordre.** Comme le
   code de niveau supérieur s'exécute dans l'ordre des inclusions mais que les corps de fonctions s'exécutent plus tard,
   seuls les usages *au chargement* (une table construite à partir d'une autre table,
   `setmetatable({}, {__index = Entity})`) dépendent de l'ordre.
4. **Une responsabilité par fichier.** Le compilateur s'en moque, mais
   `git diff` et vous-même, plus tard, non.
5. **Écrivez les chemins `--#tilemap` depuis le dossier du fichier principal.** Le chemin est
   relatif au fichier source que vous passez à `v32lua`, **y compris dans une indication
   placée dans un fichier inclus** : un `--#tilemap M "x.csv"` dans `sub/inc.lua`
   cherche `x.csv` à côté du fichier principal, pas à côté de `inc.lua` (vérifié :
   avec le fichier principal dans `/tmp/t/inc/`, l'erreur dit `tried
   '/tmp/t/inc/x.csv'`). Le répertoire depuis lequel vous compilez n'a pas
   d'importance. Un `Makefile` qui liste les sources comme
   dépendances, comme celui de la démo, recompile quand un fichier change. Voir le
   [chapitre 4](04-build-pipeline.fr.md).

Notez que `--#include` est le *seul* mécanisme ; il n'y a rien qui ressemble à un
graphe de dépendances. Si `b.lua` a besoin de `a.lua`, incluez `a.lua` d'abord,
ou faites inclure `a.lua` par `b.lua` lui-même (la règle de l'inclusion unique rend la seconde
inclusion gratuite).

## Des motifs de modules sans `require`

Sans `require`, un « module » est une convention. Tous ces motifs fonctionnent, et ils
peuvent se combiner.

**1. Une table globale comme espace de noms.** Une table par module, avec les fonctions
qui y sont attachées :

```lua
World = {}
World.score = 0

function World.init() ... end
function World.update() ... end
```

Les appelants écrivent `World.update()`. Cela se lit bien et évite les conflits de noms,
et cela a un coût à l'exécution : `World.update` est une consultation de table
suivie d'un appel indirect, là où un simple `world_update()` est un appel
direct (voir le
[chapitre 16](16-advanced-features.fr.md#conseils-de-performance)). Utilisez-le pour
le code de liaison qui s'exécute quelques fois par trame, pas pour la boucle la plus intérieure.

**2. Des fonctions globales préfixées.** Le style de la démo Breakout :
`update_paddle()`, `draw_blocks()`, `collide_ball_with_blocks()`. Chacune est
une fonction globale, appelée directement. Il n'y a pas d'espace de noms : le préfixe
en tient lieu. C'est la forme la plus rapide.

**3. Une table de constantes.** `Colors = { red = 1, ... }` coûte une consultation à
chaque utilisation. Pour les constantes qui apparaissent dans le code critique, utilisez de simples variables globales
(`COLOR_RED = 1`). La lecture d'une variable globale est un simple chargement mémoire.

**4. Des fonctions utilitaires « privées ».** La `local function` de Lua au niveau du chunk n'est
*pas* privée : elle est promue en variable globale, visible partout et
écrasée par une fonction de même nom dans un autre fichier. Les options honnêtes sont une
convention de nommage (`_helper`, ou `Module._helper`), ou définir les fonctions utilitaires
comme champs de la table du module. (Un `local` dans un simple bloc `do ... end`
au niveau du chunk est pire : le compilateur n'a aucune protection si une fonction le
lit plus tard ; évitez donc ce motif.)

**5. Des modules de données.** Un fichier qui n'est qu'un constructeur de table
(`LEVELS = { {...}, {...} }`) convient, et il est alloué une fois au démarrage.
Pour de grosses données statiques, préférez `--#tilemap` (en ROM, un mot par case, pas de
RAM) à une table Lua (en RAM, 5 + blocs).

## Nommage et variables globales

Comme tous les fichiers partagent un seul espace de noms global, un peu de discipline
paie :

* **Les constantes** en `UPPER_CASE`, dans un seul fichier. Ce sont des variables globales ordinaires ;
  rien ne vous empêche de leur affecter une valeur : la convention est donc la seule
  protection.
* **L'état** en variables globales `lower_case`, dans un seul fichier (`state.lua` dans la démo),
  initialisées au niveau supérieur ou dans `init()`.
* **Les fonctions** en `verb_noun`, avec un préfixe de domaine quand il n'y a pas de table de
  module : `update_ball`, `draw_hud`.
* **Les variables locales dans les fonctions** sont des emplacements de pile (`[BP - n]`) et ne coûtent
  rien de plus. Déclarez-les avec `local` et gardez la fonction courte.
* **Évitez les noms que le compilateur possède déjà.** Une fonction à vous nommée
  comme une fonction intrinsèque (`spr`, `rect`, `btn`, `print`, `rgba`, `color`)
  la remplace silencieusement. C'est parfois utile et souvent une erreur.
  Les points d'entrée `init`, `game_loop` et `main` sont aussi spéciaux.
* **N'utilisez pas de noms commençant par `__`.** Le compilateur les utilise pour ses
  propres étiquettes et variables temporaires.
* **Les variables globales sont peu coûteuses, mais pas sans risque.** Une lecture ou une écriture de variable globale est une
  seule instruction sur une adresse fixe, aussi rapide qu'une variable locale. Chaque variable globale
  coûte un mot de RAM. Le risque, ce sont les fautes de frappe : un nom non déclaré est simplement une
  nouvelle variable globale contenant `nil`, si bien que `scroe = scroe + 1` compile et ne fait
  rien d'utile.

Deux comportements à retenir :

* Un `local` en haut d'un fichier (en dehors de toute fonction) est une **variable globale**.
  C'est pourquoi `local m = arena.mark()` au niveau du chunk peut stocker une valeur d'arène
  dans un mot à longue durée de vie (voir le
  [chapitre 13](13-memory-and-arenas.fr.md#le-danger-des-références-pendantes)).
* Le compilateur signale les *appels à des fonctions non déclarées* et les *noms
  `ioports` inconnus* : une compilation sans erreur attrape donc beaucoup de fautes de frappe, mais pas
  les variables mal orthographiées.

## Métatables et motifs orientés objet

v32lua prend en charge la partie du système de métatables de Lua dont le code
orienté objet a besoin :

| Métaméthode | Prise en charge ? |
| --- | --- |
| `__index` (une table, ou une fonction `(t, k)` ; les chaînes fonctionnent) | oui |
| `__newindex` (une table, ou une fonction `(t, k, v)`) | oui, pour les clés que la table n'a pas |
| `__call` | oui (la table est passée comme premier argument) |
| `__tostring`, `__len`, `__metatable` | oui |
| `__add`, `__sub`, `__mul`, ..., `__unm`, `__eq`, `__lt`, `__le`, `__concat` | **non** |

avec `setmetatable`, `getmetatable`, `rawget`, `rawset`, `rawlen` et
`rawequal` disponibles. Les événements arithmétiques et de comparaison manquent
volontairement : `+`, `<` et les autres se compilent directement en instructions flottantes,
et vérifier si chaque opérande est une table ralentirait toute l'arithmétique.
Cela signifie qu'une classe de vecteurs **ne peut pas** utiliser `a + b` ; écrivez `Vec.add(a, b)`.
(Utiliser `+` sur des tables compile, mais donne un résultat dénué de sens.)

La métatable n'est consultée que lorsqu'une lecture ne trouve rien, ou qu'une écriture ajoute
une nouvelle clé. Une table sans métatable exécute le même code qu'avant.

### Une classe

```lua
Entity = {}
Entity.__index = Entity

function Entity.new(region, x, y)
    local e = { region = region, x = x, y = y, on = false }
    return setmetatable(e, Entity)
end

function Entity:draw()
    if self.on then spr(self.region, self.x, self.y) end
end

local e = Entity.new(1, 10, 20)
e:draw()                    -- Entity.draw(e) : trouvée via __index
```

`function Entity:draw()` est du sucre syntaxique pour `function Entity.draw(self)`, et
`e:draw()` pour `e.draw(e)`. L'instance `e` n'a pas de `draw` à elle : la
recherche se rabat donc sur le `__index` de la métatable, qui est `Entity`.

### L'héritage

Une sous-classe est une classe dont le `__index` de sa propre métatable est le parent : les
recherches s'enchaînent donc :

```lua
Shot = setmetatable({}, { __index = Entity })
Shot.__index = Shot

function Shot.new(x, y)
    local s = Entity.new(REGION_SHOT, x, y)
    return setmetatable(s, Shot)
end
```

Une instance cherche en elle-même, puis dans `Shot`, puis dans `Entity`.

### Ce que cela coûte

Ayez bien en tête les trois coûts, car ce sont eux qui décident de la place
de ce style.

1. **La mémoire.** Une instance est une table ordinaire : un en-tête de 5 mots
   plus un bloc de hachage (18 mots pour quatre champs au plus, 34 pour huit au
   plus ; voir le
   [chapitre 13](13-memory-and-arenas.fr.md#ce-qui-alloue-et-ce-qui-nalloue-pas)).
   Une classe à six champs coûte 5 + 34 = 39 mots par objet. Sans ramasse-miettes
   par défaut, vous créez les objets une seule fois (dans `init()`, ou par niveau
   dans une arène) et vous les réutilisez. N'appelez pas `Entity.new` pour chaque
   projectile à chaque trame. (Avec [`--gc
   marksweep`](13-memory-and-arenas.fr.md#le-ramasse-miettes----gc-marksweep)
   vous le pouvez, mais le ramasse-miettes a alors d'autant plus de travail.)
2. **Les appels de méthode.** `obj:method()` n'est pas un appel direct. Il
   cherche le nom dans l'instance (en vain, puisque la méthode vit dans la
   classe), puis dans la chaîne des métatables, puis appelle via la valeur
   fonction. Une table qui a une métatable passe aussi toujours par la routine
   de recherche générale plutôt que par le chemin rapide en ligne pour un champ
   absent. C'est sans importance pour quelques milliers d'appels par trame et
   sensible pour quelques dizaines de milliers. Dans une boucle interne, appelez
   plutôt une simple fonction globale (`draw_entity(e)`), ou sortez la recherche
   de la boucle.
3. **Les lectures et écritures de champs** sur une table dont les clés sont
   *présentes* sont rapides (`e.x` tombe directement sur son emplacement de
   hachage). Les lectures de tableau numériques (`t[i]`) sont plus rapides
   encore et sont compilées en ligne.

Autres motifs qui fonctionnent, avec le même modèle de coût :

* **`__call` comme constructeur :** `setmetatable(Entity, { __call = function(cls, ...) return cls.new(...) end })` vous permet d'écrire `Entity(1, 10, 20)`.
* **`__tostring`** pour les sorties de débogage (la chaîne qu'il renvoie est une
  nouvelle allocation comme une autre).
* **`__newindex`** pour intercepter les affectations à des champs mal
  orthographiés dans une compilation de développement. Il ne se déclenche que
  pour les clés que la table n'a pas.
* **Valeurs par défaut** via `__index = defaults_table`.
* **La composition** (une entité contient une table de composants) fonctionne,
  et chaque composant est une table de plus ; comptez les mots.

Ce qui n'a *pas* de sens ici : la surcharge d'opérateurs (non prise en charge),
`__gc` (non pris en charge ; le ramasse-miettes de `--gc marksweep` n'exécute aucun finaliseur), et les chaînes d'héritage profondes dans les chemins critiques (chaque
niveau est une recherche de plus).

> [!TIP]
> Un compromis très efficace : utilisez des classes pour les choses qui
> existent en petit nombre et changent rarement (le monde, un boss, un menu), et
> **une structure de tableaux plus de simples fonctions** pour les choses qui
> existent par centaines (projectiles, particules) : `bx[i]`, `by[i]`, `bon[i]`,
> et `update_bullets()`.

## Un exemple complet : un petit jeu de tir

[`examples/ch15-multifile/`](examples/ch15-multifile/) est un jeu multi-fichier
minuscule mais complet, qui combine tout ce qui précède : un vaisseau qui se
déplace et tire, une rangée d'ennemis, une réserve (*pool*) de tirs, des classes
avec héritage, et l'inclusion d'une bibliothèque. Il est fait pour être lu, pas
pour être admiré.

```text
ch15-multifile/
  shooter.lua            entry file: hints, includes, init, game_loop
  make_assets.py         generates assets/sprites.png (Pillow)
  assets/sprites.png     four 16 x 16 sprites in a row
  src/config.lua         constants
  src/entity.lua         Entity class and a Shot subclass
  src/world.lua          World "module": init, fire, update, draw
```

Le fichier d'entrée :

```lua
--#title "Ch15: a multi-file project"
--#texture SPRITES "assets/sprites.png"

--#include "video.lua"
--#include "src/config.lua"
--#include "src/entity.lua"
--#include "src/world.lua"

function init()
    ioports.gpu.texture = SPRITES
    -- l'utilitaire de video.lua : quatre régions 16x16 en rangée, ids 1..4
    define_region_matrix(1,   0, 0,  15, 15,  0, 0,  4, 1,  0)
    World.init()
end

function game_loop()
    World.update()
    World.draw()
end
```

Compilez-le (depuis le dossier de l'exemple, avec la bibliothèque dans le chemin
de recherche) :

```sh
cd examples/ch15-multifile
python3 make_assets.py
V32LUA_INCLUDE=/path/to/v32lua/lib v32lua --no-build-scripts -o /tmp/shooter.asm shooter.lua
```

Ce qu'il faut regarder :

* **`video.lua`** est inclus en premier. `define_region_matrix` remplace
  quatre blocs de `ioports.gpu.minX ...` écrits à la main par une seule ligne.
* **`entity.lua`** définit `Entity.new`, une sous-classe `Shot` et une méthode
  `Shot:update`. `Shot` est construite au chargement avec
  `setmetatable({}, {__index = Entity})`, ce qui fonctionne parce que `Entity`
  a été définie quelques lignes plus haut dans le même fichier. `config.lua` est
  inclus en premier pour que les constantes existent ; elles ne servent ici
  qu'à l'intérieur de corps de fonctions, donc l'ordre n'aurait pas d'importance
  pour elles.
* **`world.lua`** illustre le motif « module » : une seule table globale `World`.
  `World.init()` crée chaque entité une seule fois ; les tirs forment une
  **réserve** (le drapeau `on` marque un emplacement libre), donc `World.fire()`
  n'alloue rien.
* `game_loop()` ne contient aucune allocation : pas de `..`, pas de
  constructeurs. Le score est dessiné avec un appel `print` séparé pour le
  nombre.

<details>
<summary>src/entity.lua</summary>

```lua
-- entity.lua : une toute petite classe.  Entity est la « table de classe » ; les
-- instances la reçoivent comme métatable, donc une méthode introuvable dans
-- l'instance est trouvée dans Entity (via __index).

Entity = {}
Entity.__index = Entity

-- constructeur : UNE seule allocation de table par entité (4 clés tiennent dans
-- le premier bloc de hachage, 23 mots de tas).  Appelez-le depuis init(), jamais à chaque trame.
function Entity.new(region, x, y)
    local e = {region = region, x = x, y = y, on = false}
    return setmetatable(e, Entity)
end

function Entity:place(x, y)
    self.x, self.y, self.on = x, y, true
end

function Entity:draw()
    if self.on then
        spr(self.region, self.x, self.y)
    end
end

-- Une sous-classe : Shot cherche d'abord dans Shot, puis dans Entity.
Shot = setmetatable({}, {__index = Entity})
Shot.__index = Shot

function Shot.new(x, y)
    local s = Entity.new(REGION_SHOT, x, y)
    return setmetatable(s, Shot)
end

function Shot:update()
    if self.on then
        self.y = self.y - SHOT_SPEED
        if self.y < -16 then self.on = false end
    end
end
```

</details>

<details>
<summary>src/world.lua</summary>

```lua
-- world.lua : le motif « module ».  Il n'y a pas de require(), donc un module est
-- une table globale, remplie par des fonctions définies dans un fichier inclus.
-- Les autres fichiers appellent World.update(), World.draw() ...

World = {}

World.ship  = nil
World.shots = {}
World.foes  = {}
World.score = 0

function World.init()
    World.ship = Entity.new(REGION_SHIP, SCREEN_W // 2 - 8, SCREEN_H - 40)
    World.ship.on = true
    for i = 1, MAX_SHOTS do
        World.shots[i] = Shot.new(0, 0)
    end
    for i = 1, MAX_ENEMIES do
        World.foes[i] = Entity.new(REGION_ENEMY, 40 + i * 44, 40)
        World.foes[i].on = true
    end
end

function World.fire()
    for i = 1, MAX_SHOTS do
        local s = World.shots[i]
        if not s.on then
            s:place(World.ship.x + 6, World.ship.y - 8)
            return
        end
    end
end

local function overlap(a, b)
    return a.x < b.x + 14 and b.x < a.x + 14
       and a.y < b.y + 14 and b.y < a.y + 14
end

function World.update()
    local ship = World.ship
    if btn(0) and ship.x > 0 then ship.x = ship.x - SHIP_SPEED end
    if btn(1) and ship.x < SCREEN_W - 16 then ship.x = ship.x + SHIP_SPEED end
    if btnp(5) then World.fire() end

    for i = 1, MAX_SHOTS do
        local s = World.shots[i]
        s:update()
        if s.on then
            for j = 1, MAX_ENEMIES do
                local f = World.foes[j]
                if f.on and overlap(s, f) then
                    f.on, s.on = false, false
                    World.score = World.score + 10
                end
            end
        end
    end
end

function World.draw()
    ioports.gpu.clear("black")
    for i = 1, MAX_ENEMIES do World.foes[i]:draw() end
    for i = 1, MAX_SHOTS  do World.shots[i]:draw() end
    World.ship:draw()
    print(8, 8, "SCORE")
    print(64, 8, World.score)
end
```

</details>

`src/config.lua` ne contient que les constantes (`SCREEN_W`, `SCREEN_H`,
`MAX_SHOTS`, `MAX_ENEMIES`, `SHIP_SPEED`, `SHOT_SPEED` et les quatre
identifiants `REGION_*`).

## Étude de cas : la démo Breakout

`demos/v32_breakout/` dans le dépôt de v32lua est un vrai jeu multi-fichier
(environ 800 lignes) écrit dans le style à fonctions simples. Son organisation :

```text
demos/v32_breakout/
  breakout.lua          48 lines: hints, includes, init(), game_loop()
  src/constants.lua     72 lines: sizes, speeds, timings, region ids
  src/state.lua         26 lines: game state globals, set_state(), start_new_game()
  src/graphics.lua     105 lines: region setup, text and HUD helpers
  src/blocks.lua       197 lines: block grid, collision with blocks
  src/gameplay.lua     222 lines: paddle, ball, paddle collision
  src/screens.lua      122 lines: update_*/draw_* for each screen
  levels/level1.csv     the level as a tilemap
  assets/sprites.png
  Makefile              asm, vbin, vtex, v32 targets; sources as dependencies
```

Le fichier d'entrée déclare les indications de cartouche et inclut les fichiers
dans l'ordre des dépendances :

```lua
--#title "V32 Breakout"
--#version "0.3.2"
--#texture sprites "assets/sprites.png"
--#tilemap LEVEL1 "levels/level1.csv"

--#include "src/constants.lua"
--#include "src/state.lua"
--#include "src/graphics.lua"
--#include "src/blocks.lua"
--#include "src/gameplay.lua"
--#include "src/screens.lua"
```

Un détail du fichier de constantes de la démo : `FONT_CHAR_WIDTH` vaut **10**,
la largeur des caractères 10 x 20 de la police du BIOS, c'est-à-dire l'avance de
`print()` à chaque caractère. Jusqu'à 20261126-dev il valait 8, si bien que le
texte centré ou aligné à droite était placé trop à gauche ; 20261128-dev l'a
corrigé. Tout code qui place du texte à la main doit utiliser 10.

Ce qui vaut la peine d'être copié :

* **Une machine à états dans `game_loop()`.** Une globale, `game_state`, prend
  une valeur dans une table de constantes `STATE_*`. `game_loop()` est une
  simple chaîne `if/elseif` qui appelle `update_X()` et `draw_X()` pour l'état
  courant. Chaque écran (titre, prêt, en jeu, mort, fin de partie, niveau
  terminé) correspond à deux fonctions dans `screens.lua`. Les transitions
  passent par `set_state()`, qui remet aussi à zéro le compteur de trames propre
  à l'état.
* **Données de niveau immuables, état d'exécution modifiable.** La carte de
  tuiles `LEVEL1` est la *conception* du niveau ; elle n'est lue qu'avec
  `tilemap.get`. Les blocs que le joueur a détruits sont suivis dans une table
  `block_active` séparée, donc mourir et recommencer n'oblige jamais à restaurer
  la carte. Comparez avec la copie en RAM à la première écriture du
  [chapitre 14](14-tilemaps-and-saves.fr.md#dabord-en-rom-en-ram-à-la-première-écriture).
* **Des fonctions globales simples et préfixées**, appelées directement : pas de
  tables d'espaces de noms, pas d'appels de méthode dans les chemins critiques.
* **Les constantes dans un seul fichier**, utilisées partout par leur nom, y
  compris pour le calcul du pas de placement des blocs.
* **Un savoir sur le GPU durement acquis, consigné dans un commentaire.**
  `draw_playfield_borders()` note que `spr()` laisse la couleur multiplicative et
  le mode de mélange du GPU positionnés ; après des dessins teintés, la fonction
  fait donc un `spr()` hors écran avec les arguments par défaut pour les
  réinitialiser avant de dessiner du texte. Le README de la démo raconte le bogue
  qui y a mené.

Et une chose à améliorer, en guise d'exercice du
[chapitre 13](13-memory-and-arenas.fr.md) : `draw_hud()` construit
`"LIVES " .. lives` et `"SCORE " .. format_score(score)` à **chaque trame**, et
`format_score()` construit une seconde chaîne. D'après mon décompte du code,
avec un score de 100 cela fait environ 26 mots de tas par trame, si bien que dans
le mode de tas par défaut un jeu laissé tourner épuiserait le tas en trois
quarts d'heure environ. Deux corrections : dessiner l'étiquette et le nombre par
des appels `print` séparés (`print()` dessine les nombres sans allouer), ou
compiler avec `--gc arena` et entourer le corps de `game_loop()` de
`arena.mark()` / `arena.release(m)`. Rien de ce que fabrique le HUD n'est
conservé au-delà de la trame, donc la version à arène est sûre et passe
`--gc-check`.

---

← [14. Cartes de tuiles et sauvegardes](14-tilemaps-and-saves.fr.md) · [Index](README.fr.md) · [16. Fonctionnalités avancées](16-advanced-features.fr.md) →
