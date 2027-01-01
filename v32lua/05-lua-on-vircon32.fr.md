[English](05-lua-on-vircon32.md) | [Español](05-lua-on-vircon32.es.md) | **Français**

# 5. Lua sur Vircon32

v32lua compile le Lua en langage d'assemblage Vircon32, que l'assembleur
transforme en code de la cartouche. Il n'y a ni
interpréteur ni bytecode, donc le Lua que vous écrivez se comporte comme du Lua sur
la plupart des points, mais diffère sur une poignée de points qui comptent pour les jeux :
chaque nombre est un flottant 32 bits, rien n'est libéré par un ramasse-miettes par
défaut, quelques fonctions standard manquent, et beaucoup de noms que vous tapez
(`spr`, `btn`, `ioports.gpu.x`, ...) ne sont pas du tout des fonctions mais des
raccourcis que le compilateur transforme en instructions matérielles.

Ce chapitre n'est pas un cours de Lua. Il couvre le sous-ensemble de Lua dont vous avez besoin
pour développer des jeux et, surtout, ce qui est différent ici. Si
vous n'avez jamais vu de Lua, lisez d'abord un court tutoriel (le livre « Programming
in Lua » est gratuit en ligne) et revenez.

Ce document décrit v32lua `20270101-release`. Le sous-ensemble du langage
continue de s'étoffer ; là où quelque chose risque de changer, le texte dit « au
moment de la rédaction ».

## Sommaire

- [Le modèle mental](#le-modèle-mental)
- [Où s'exécute le code](#où-sexécute-le-code)
- [Valeurs et types](#valeurs-et-types)
- [Nombres](#nombres)
- [Chaînes](#chaînes)
- [Tables](#tables)
- [Fonctions, fermetures et retours multiples](#fonctions-fermetures-et-retours-multiples)
- [Locales et globales](#locales-et-globales)
- [Structures de contrôle](#structures-de-contrôle)
- [Métatables](#métatables)
- [Le sous-ensemble de la bibliothèque standard](#le-sous-ensemble-de-la-bibliothèque-standard)
- [Ce qui n'est pas disponible](#ce-qui-nest-pas-disponible)
- [Intrinsèques : les noms que reconnaît le compilateur](#intrinsèques--les-noms-que-reconnaît-le-compilateur)
- [Mots de couleur bruts et la mise en garde sur nil](#mots-de-couleur-bruts-et-la-mise-en-garde-sur-nil)
- [Bizarreries du compilateur à connaître](#bizarreries-du-compilateur-à-connaître)
- [Un mot sur la mémoire](#un-mot-sur-la-mémoire)
- [Assembler le tout](#assembler-le-tout)

## Le modèle mental

Trois faits expliquent l'essentiel de ce qui suit.

1. **Chaque valeur est un mot de 32 bits.** Un nombre est un simple float32
   IEEE 754. Tout le reste (nil, booléens, chaînes, tables, fonctions)
   est codé dans un motif binaire qu'un vrai flottant ne peut jamais avoir (une
   « boîte NaN », *NaN box*), avec une adresse de 22 bits ou une petite constante dans les bits de poids faible.
   Une valeur coûte donc un mot de RAM où qu'elle se trouve, et l'arithmétique est
   l'instruction flottante du CPU lui-même, sans étape de déballage. Les détails
   au niveau des bits se trouvent dans le fichier amont
   [NaN_boxing.md](https://github.com/wedge1020/v32lua/blob/main/doc/NaN_boxing.md) ;
   vous en aurez rarement besoin.
2. **Le compilateur connaît des noms.** `ioports.gpu.x = 10` n'est pas une écriture
   dans une table ; c'est une instruction `OUT`. `spr(...)`, `btn(...)`,
   `music.play(...)` et compagnie sont de même reconnus par leur nom et
   transformés en code en ligne ou en appel à une routine intégrée. On les
   appelle des *intrinsèques* (voir plus bas).
3. **Par défaut, le tas ne fait que grandir.** Les tables, les chaînes construites à l'exécution et
   les fermetures sont découpées dans la RAM par un allocateur à pointeur incrémental (*bump allocator*), et rien n'est libéré
   à moins d'activer un [mode de tas](13-memory-and-arenas.fr.md#choisir-un-mode-de-tas). C'est très bien pour un jeu qui alloue ses tables dès le départ et
   les réutilise, et fatal pour un jeu qui construit de nouvelles tables et chaînes
   à chaque trame. Voir [Un mot sur la mémoire](#un-mot-sur-la-mémoire).

> [!NOTE]
> Comme le compilateur génère du code à partir des noms, une faute de frappe dans une
> propriété `ioports` ou l'appel d'une fonction qui n'existe pas est une erreur
> *à la compilation*, pas une surprise à l'exécution. Lisez les messages du
> compilateur ; ils sont en général précis.

## Où s'exécute le code

Un programme est un ensemble de déclarations de premier niveau plus des points d'entrée. Le
compilateur a besoin d'au moins l'un de `main()` ou `game_loop()` (le chapitre 6
explique la différence) et, en option, de `init()`.

```lua
speed = 2.5                 -- une globale, initialisée avant que quoi que ce soit ne s'exécute
local lives = 3             -- une locale de niveau fichier : stockée elle aussi comme globale

function init()             -- s'exécute une fois, avant main()/game_loop()
    ioports.gpu.bgcolor = 0xFF003366
end

function game_loop()        -- s'exécute une fois par trame
    -- ...
end
```

Les instructions de premier niveau (la ligne `speed = 2.5` ci-dessus, ou un constructeur
de table) s'exécutent une fois au démarrage, avant `init()`. Utilisez-les pour les
constantes, les tables et les définitions de fonctions. Mettez tout ce qui dessine ou
réagit aux entrées dans une fonction.

Deux détails à retenir :

* Un `local` déclaré au premier niveau du fichier (hors de toute
  fonction) est **promu en globale** : sinon, son stockage serait
  un emplacement de pile dans un cadre déjà terminé. Il se comporte toujours
  comme une locale pour la portée, et il en va de même des locales de premier niveau insérées
  avec `--#include`.
* Un `local` à l'intérieur d'un simple `do ... end`, ou du corps d'un `if`/`while`/`for`
  au niveau du fichier, qu'une fonction lit ensuite n'est pas diagnostiqué au
  moment de la rédaction. Déclarez ces variables au premier niveau du
  fichier, ou à l'intérieur de la fonction.

## Valeurs et types

| Type | Exemples | Remarques |
|---|---|---|
| `nil` | `nil` | Valeur absente. Stocker `nil` dans une table supprime la clé. |
| `boolean` | `true`, `false` | Seuls `nil` et `false` sont faux. |
| `number` | `3`, `-0.5`, `0xFF`, `1e-3` | Float32. Pas de sous-type entier. (Le [mode entier](16-advanced-features.fr.md#mode-entier---int) les rend tous entiers.) |
| `string` | `"hi"`, `'hi'`, `[[long]]` | Immuables ; voir [Chaînes](#chaînes). |
| `table` | `{}`, `{1, 2}`, `{x = 1}` | La seule structure de données. |
| `function` | `function() end` | De première classe ; fermetures prises en charge. |

`type(v)` renvoie les noms habituels (`"number"`, `"string"`, `"table"`,
`"function"`, `"boolean"`, `"nil"`). Il n'y a ni `userdata` ni
`thread`.

> [!WARNING]
> **Zéro est vrai.** Comme dans tout Lua, `0` et `""` sont vrais. Cela piège
> sur Vircon32 parce que beaucoup de ports matériels renvoient de simples entiers :
> `if ioports.inp.left then` est *toujours* vrai, même quand le bouton est
> relâché, car un bouton relâché se lit comme un nombre `<= 0`. Comparez
> explicitement (`if ioports.inp.left > 0 then`) ou utilisez `btn()`, qui
> renvoie un vrai booléen. Les ports réellement booléens
> (`ioports.inp.status`, `ioports.mem.connected`, ...) renvoient déjà
> `true`/`false`.

## Nombres

Il y a exactement un type de nombre : la simple précision IEEE 754. Cette seule
décision façonne tout le reste de la section.

**Précision.** Un float32 a 24 bits significatifs. Les nombres entiers sont
exacts jusqu'à 2^24 = 16 777 216 ; au-delà, ajouter 1 peut laisser la valeur
inchangée (`16777216 + 1` vaut toujours `16777216`). Les fractions ne sont jamais
exactes en binaire, donc ne comparez pas des flottants calculés avec `==` ; comparez
des plages (`x >= 100`) ou travaillez en unités entières. C'est largement suffisant pour
les coordonnées, la santé, les scores et les compteurs de trames, et insuffisant pour
des horodatages en millisecondes ou pour ranger une valeur de 32 bits dans un nombre
Lua.

> [!NOTE]
> Ce chapitre décrit le mode par défaut, le **mode flottant**. L'option `--int`
> compile un programme avec des entiers 32 bits à la place, ce qui garde les 32 bits
> et change ce que fait `/`. Elle est décrite au
> [chapitre 16](16-advanced-features.fr.md#mode-entier---int).

**Opérateurs.** `+ - * /` correspondent directement aux instructions flottantes du CPU.
Les autres ont le sens qu'ils ont en Lua, qui diffère du C :

| Expression | Résultat | Remarque |
|---|---|---|
| `7 // 2` | `3` | Division entière par défaut (une division flottante, puis un arrondi inférieur). |
| `-7 // 2` | `-4` | Arrondit vers moins l'infini, pas vers zéro. |
| `-7 % 3` | `2` | `a % b` vaut `a - floor(a / b) * b` : le signe suit `b`. |
| `math.fmod(-7, 3)` | `-1` | Le reste à la manière du C, si vous le voulez. |
| `2 ^ 10` | `1024` | Puissance. |
| `5 / 0` | très grand nombre positif | Voir plus bas. |
| `5 % 0` | `0` | Pas d'erreur. |

**La division par zéro n'échoue pas.** Le vrai Lua donne `inf` ou `nan`. Ici,
ces motifs binaires entreraient en collision avec les étiquettes utilisées pour les chaînes et les
tables, et le CPU de Vircon32 déclenche une erreur matérielle sur une division par
zéro ; le compilateur substitue donc des réponses finies : `x / 0` et `x // 0`
donnent plus ou moins `math.huge` (qui est ici un grand nombre fini,
environ 3,4e15, pas un véritable infini ; un float32 peut contenir des nombres plus grands),
`x % 0` donne `0`, et
`math.log(0)`, `math.sqrt(-4)` et autres cas semblables donnent des
valeurs de remplacement finies. Le tableau complet se trouve dans le fichier amont
[NaN_boxing.md](https://github.com/wedge1020/v32lua/blob/main/doc/NaN_boxing.md#arithmetic-with-no-boxable-answer).
La règle pratique : une division par zéro ne fera pas planter votre jeu, mais le
nombre qu'elle produit n'a aucun sens, alors protégez-vous-en.

**L'arithmétique sur des non-nombres n'est pas vérifiée.** Une chaîne numérique est
convertie (`"5" + 1` vaut `6`), comme en Lua. `nil + 1` ou `"abc" + 1` ne
déclenche *pas* d'erreur ; le résultat n'a simplement aucun sens. La seule
exception est la boucle `for` numérique, qui s'arrête sur un écran d'erreur d'exécution
(`'FOR' LIMIT MUST BE A NUMBER`) si son début, sa limite ou son pas n'est
pas un nombre.

**Les opérateurs bit à bit** (`& | ~ << >>`, `~` unaire) existent, travaillent sur des mots de
32 bits et reconvertissent en float32. Les opérandes sont arrondis à l'entier inférieur et pris
modulo 2^32, `>>` est un décalage logique, et le résultat ne garde que 24
bits significatifs, donc des masques comme `0xFF000000` sont exacts mais `0xDEADBEEF`
est arrondi. Les expressions de littéraux sont calculées à la compilation.

**Les ports entiers tronquent.** Les ports matériels qui contiennent des entiers
(`ioports.gpu.x`, `region`, `minX`, ...) convertissent le nombre que vous
écrivez par une troncature vers zéro :

```lua
ioports.gpu.x = 12.7     -- stocke 12
ioports.gpu.x = -12.7    -- stocke -12 (vers zéro, pas un arrondi inférieur)
```

Un *littéral* numérique est au contraire stocké sous forme de son mot de 32 bits exact, ce qui
explique pourquoi `ioports.gpu.bgcolor = 0xFF003366` fonctionne alors que cette valeur
ne tient pas exactement dans un float32. Les flottants que vous calculez, c'est autre chose ; voir
[Mots de couleur bruts](#mots-de-couleur-bruts-et-la-mise-en-garde-sur-nil). Les ports flottants
(`gpu.scaleX`, `gpu.angle`, `spu.chanvolume`, ...) stockent le nombre tel
quel.

**Forme textuelle.** Convertir un nombre en chaîne (`tostring`,
concaténation, `print`) affiche les nombres entiers sans point décimal
(`5`, pas `5.0`) et les autres nombres avec jusqu'à six chiffres après la virgule et
sans zéros finaux (`0.5`, `2.25`).

**Littéraux.** Les formes décimale, hexadécimale (`0xFF`) et à exposant
(`1e-3`, `2.5E4`) sont acceptées. Il n'y a pas de littéral caractère `'x'` ; utilisez
`string.byte("x")` ou le code numérique.

## Chaînes

Les chaînes sont des suites immuables de codes de caractères, comparées par leur
contenu (`"a" .. "b" == "ab"` est vrai, et les chaînes servent de clés de table par
contenu). Il en existe deux sortes en mémoire, et la différence compte :

* **Chaînes en ROM.** Chaque littéral chaîne de votre source est collecté à la
  compilation, dédoublonné et stocké dans la ROM de la cartouche. Elles n'utilisent
  pas de RAM, et les afficher ou les comparer ne coûte pas cher.
* **Chaînes en RAM.** Tout ce qui est construit pendant que le jeu tourne (`..`,
  `string.sub`, `string.format`, `tostring` d'un nombre que vous gardez, ...) est
  alloué sur le tas, à raison d'environ un mot par caractère plus un petit
  en-tête, et n'est **jamais libéré** dans le mode par défaut.

```lua
local title = "GAME OVER"                 -- ROM : gratuit
local msg   = "Score: " .. score          -- RAM : alloue à chaque exécution
```

La concaténation dans une boucle par trame est donc une fuite lente : 60 nouvelles chaînes
par seconde. Trois habitudes l'évitent :

* Construisez une chaîne une fois et réutilisez-la (quand le score change, pas à chaque
  trame).
* Affichez l'étiquette et le nombre séparément. `print(x, y, score)` avec
  un nombre le convertit dans un tampon de travail et n'alloue rien de
  permanent.
  ```lua
  print(10, 10, "SCORE")
  print(90, 10, score)         -- aucune allocation
  ```
* Utilisez `--gc arena` et encadrez la trame par `arena.mark()` /
  `arena.release(m)`, ou laissez le ramasse-miettes de `--gc marksweep` faire le ménage
  (chapitre 13).

`#s` est la longueur. Il n'y a pas de `s[i]` ; utilisez `string.sub(s, i, i)` ou
`string.byte(s, i)`. Les caractères sont des codes dans la plage de la police du BIOS,
proche de Windows-1252, pas de l'UTF-8 ; gardez donc les chaînes du source en ASCII
à moins de savoir que la police a le glyphe.

Les méthodes de chaîne fonctionnent sur les valeurs : `s:sub(2, #s)`, `("abc"):upper()`,
`s:len()`. Voir la [liste de la bibliothèque](#le-sous-ensemble-de-la-bibliothèque-standard) pour ce que
chaque fonction prend réellement en charge ; `find` et `gsub` sont de simples opérations
sur des sous-chaînes, pas des moteurs de motifs.

## Tables

Les tables sont à la fois des tableaux et des dictionnaires, et leur implémentation est
divisée en conséquence :

* **Partie tableau.** Les clés entières `1, 2, 3, ...` vivent dans un simple tableau
  de mots qui grandit en doublant. Lectures et écritures sont en O(1).
* **Partie hachage.** Tout le reste (clés chaînes, nombres fractionnaires ou
  négatifs, tables comme clés, grands trous) vit dans une table de hachage à
  adressage ouvert. Les clés chaînes sont hachées selon leur *contenu*, et les clés littérales portent un hachage
  précalculé par le compilateur, donc `obj.field` est rapide.

```lua
local list = {10, 20, 30}
list[#list + 1] = 40            -- ajout en fin : O(1)
local pos = {x = 3, y = 4}      -- partie hachage
pos.z = 5
pos.x = nil                     -- supprime une clé
```

`#t` donne la longueur de la partie séquence, comme en Lua : fiable pour
les tables sans trous (`{1, 2, 3}`), plus ou moins indéfinie pour les tables avec des
trous `nil`. Utilisez une variable de comptage séparée si vous avez besoin de trous.

`ipairs(t)` parcourt `1, 2, 3, ...` jusqu'au premier `nil` ; `pairs(t)`
visite chaque clé dans un ordre non spécifié (n'en dépendez pas). Les deux
sont compilés en itérateurs d'exécution dédiés ; il n'y a pas de fonction `next()` à
appeler à la main. Les itérateurs personnalisés (`for x in iter, state, init do`) fonctionnent aussi.

`table.insert`, `table.remove`, `table.sort` (avec une fonction de comparaison
facultative), `table.concat`, `table.unpack`, `table.pack` et `table.move`
sont disponibles. Notez qu'il n'y a **pas de `unpack` nu** ; écrivez
`table.unpack`.

Créer une table alloue de la mémoire ; créez donc les objets du jeu dans `init()` et réutilisez-les
(une réserve avec un drapeau `active` est le schéma classique) plutôt que de
fabriquer `{x=..., y=...}` à chaque trame.

## Fonctions, fermetures et retours multiples

```lua
local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function minmax(a, b)            -- plusieurs résultats
    if a < b then return a, b end
    return b, a
end
local lo, hi = minmax(9, 4)            -- 4, 9
```

* **Retours multiples.** Les trois premières valeurs reviennent dans des registres
  et les suivantes passent par un petit tampon réservé. Un appel ou `...` en
  *dernier* élément d'une liste se développe en toutes ses valeurs (`f(a, g())`,
  `{g()}`, `return x, ...`), jusqu'à **32 valeurs** ; au-delà, elles sont
  abandonnées.
* **Arguments variables.** `function f(...)` fonctionne, mais il n'y a pas de `select()`.
  Récupérez-les avec `local t = {...}` et utilisez `#t` et `t[i]` (l'
  [exemple](#assembler-le-tout) le fait).
* **Fermetures.** Une fonction peut capturer les locales qui l'entourent. Les variables
  capturées sont partagées entre les fermetures qui les capturent, exactement
  comme en Lua :
  ```lua
  local function counter()
      local n = 0
      return function() n = n + 1; return n end
  end
  local next_id = counter()
  next_id()      -- 1
  next_id()      -- 2
  ```
  Une fermeture est un enregistrement sur le tas, donc créer des fermetures dans une boucle critique a le
  même coût que créer des tables.
* **Méthodes.** `function Obj.f(a) end` et `function Obj:f(a) end` sont
  du sucre syntaxique pour stocker une fonction sous une clé ; `obj:f(x)` passe `obj` comme
  premier argument caché `self`.
* **La récursivité** fonctionne. Chaque appel utilise de la pile, et la pile vit dans la
  même RAM de 4M mots que le tas, donc une récursivité très profonde est une mauvaise idée.
* **Les noms de fonctions sont des globales.** `function f() end` au premier niveau
  crée une globale ; une `local function` reste locale.

`return` sans valeur est permis partout (y compris dans `main()` et à l'intérieur de
`if` ou de boucles) et renvoie `nil`.

## Locales et globales

Les globales vivent à des adresses fixes en RAM ; les locales vivent dans le cadre de pile
de la fonction. Les deux se lisent ou s'écrivent en un seul chargement ou stockage, donc la différence de vitesse est
faible, mais les locales restent le meilleur choix par défaut :

* Une locale dont le compilateur voit qu'elle ne contient jamais que des nombres lui permet de sauter
  la vérification « est-ce vraiment un nombre ? » dans l'arithmétique. Une globale peut contenir
  n'importe quoi, donc l'arithmétique sur une globale coûte quelques instructions de plus
  pour détecter (et convertir) une chaîne numérique.
* Les locales gardent les noms hors de l'espace de noms global, où ils pourraient entrer en collision
  avec des intrinsèques ou avec des noms de fichiers insérés par `--#include`.

Utilisez des globales pour l'état qui doit survivre d'une trame et d'une fonction à l'autre
(`player`, `score`, tables), et des locales pour tout ce qui est temporaire. Les déclarations
`local` de premier niveau (promues en globales, voir plus haut) sont un bon compromis
pour l'état privé d'un module dans un seul fichier.

> [!TIP]
> Les boucles critiques gagnent à mettre en cache un champ de table ou un long chemin dans une locale :
> `local px = player.x` une fois, puis utilisez `px`, plutôt que d'indexer la
> table cinq fois.

## Structures de contrôle

Toutes les structures de contrôle de Lua sont disponibles : `if / elseif / else`,
`while`, `repeat ... until`, le `for i = a, b [, step]` numérique, le `for`
générique `for k, v in ...`, `break`, `goto` et `::labels::` (l'idiome habituel
`goto continue` fonctionne, y compris avec le même nom d'étiquette dans plusieurs
boucles). `and`/`or` sont court-circuités et renvoient l'opérande, donc
`x = x or 10` fonctionne pour les valeurs par défaut.

Le `for` numérique évalue sa limite et son pas une seule fois, et la variable de boucle
est une copie : affecter `i` dans le corps ne change pas
l'itération. Un pas de 0 n'est pas une erreur ici.

## Métatables

`setmetatable`, `getmetatable`, `rawget`, `rawset`, `rawlen` et
`rawequal` sont pris en charge, avec ces métaméthodes :

| Événement | Pris en charge |
|---|---|
| `__index` (table ou fonction) | oui, les chaînes fonctionnent |
| `__newindex` (table ou fonction) | oui, pour les clés que la table n'a pas |
| `__call` | oui |
| `__tostring`, `__len`, `__metatable` | oui |
| `__add`, `__sub`, `__mul`, `__eq`, `__lt`, `__le`, `__concat`, `__unm`, ... | **non** |

Les opérateurs sont compilés en simples instructions flottantes ; vérifier pour chaque opérande s'il s'agit
d'une table ralentirait toute l'arithmétique, donc la surcharge des opérateurs n'existe tout simplement
pas. Une classe vecteur a besoin d'appels de méthodes (`a:add(b)`) plutôt que de
`a + b`. Les modèles de classes sont traités au chapitre 15.

```lua
Vec = {}
Vec.__index = Vec
function Vec.new(x, y) return setmetatable({x = x, y = y}, Vec) end
function Vec:len2() return self.x * self.x + self.y * self.y end

local v = Vec.new(3, 4)
local n = v:len2()          -- 25
```

## Le sous-ensemble de la bibliothèque standard

Au moment de la rédaction :

| Bibliothèque | Disponible |
|---|---|
| base | `type tostring tonumber pairs ipairs setmetatable getmetatable rawget rawset rawlen rawequal` |
| `math` | `abs acos asin atan atan2 ceil cos cosh deg exp floor fmod frexp ldexp log log10 max min modf pow rad random randomseed sin sinh sqrt tan tanh`, constantes `pi huge e` |
| `string` | `byte char find format gsub len lower rep reverse sub upper` |
| `table` | `concat insert move pack remove sort unpack` |
| `system` | `wait halt date time frames cycles` (propre à Vircon32 ; chapitre 6) |

Remarques sur celles qui ne sont pas tout à fait ce que vous attendez :

* `string.find(s, pat)` et `string.gsub(s, pat, repl)` font une recherche ou un
  remplacement de **sous-chaîne simple**. Il n'y a pas de motifs Lua, pas de captures,
  `find` ne renvoie que l'indice de début, et il n'y a pas d'argument `init`.
  `string.match` et `string.gmatch` n'existent pas. Pour analyser du texte, bouclez avec
  `string.byte`/`string.sub`.
* `string.format` prend en charge `%d %i %u %f %e %g %s %c %q %x %X` et `%%`,
  avec largeur, précision et les drapeaux `-` et `0`. Les drapeaux `+`, espace et `#`
  ne sont pas reconnus. Appelez-la sous la forme `string.format(...)`, pas comme une
  méthode.
* `math.random()` renvoie un flottant dans `[0, 1)` ; `math.random(n)` un
  entier dans `[1, n]` ; `math.random(m, n)` un entier dans `[m, n]`. Elle
  lit le générateur aléatoire matériel de la console, donc la suite est identique à chaque
  démarrage tant que vous ne l'avez pas initialisée (chapitre 6).
* `math.pi` vaut 3,14159... ; les fonctions trigonométriques travaillent en radians.
* `table.sort` a besoin d'une fonction de comparaison qui soit un « strictement inférieur »
  (`a < b`, jamais `<=`), comme en Lua standard.
* `tostring` et `tonumber(s [, base])` fonctionnent comme en Lua.

## Ce qui n'est pas disponible

Ces éléments ne sont pas (encore) implémentés. Presque tous arrêtent la compilation avec
une erreur, vous le découvrez donc immédiatement.

| Absent | Pourquoi / que faire à la place |
|---|---|
| `pcall`, `error`, `assert` | Pas de mécanisme d'exceptions. Validez les entrées, renvoyez `nil`/`false` et vérifiez-les. Utilisez [`ioports`/`print`](#intrinsèques--les-noms-que-reconnaît-le-compilateur) pour afficher un message de débogage. |
| `coroutine.*` | Non implémenté. Écrivez une machine à états : une variable qui contient l'état courant et une fonction par état (chapitre 6). |
| `select`, `next` | Utilisez `local t = {...}` avec `#t`, et `pairs`. |
| `unpack` nu | `table.unpack`. |
| `string.match`, `string.gmatch` | Bouclez avec `string.byte` / `string.sub`, ou `string.find` pour une sous-chaîne fixe. |
| Caractères de motif dans `find`/`gsub` | Le motif est toujours du texte littéral. |
| `os.*`, `io.*`, `debug.*`, `utf8.*`, `package.*` | Il n'y a ni système d'exploitation, ni système de fichiers, ni débogueur, ni bibliothèque Unicode, ni système de modules : c'est une erreur de compilation. Utilisez `system.date()` / `system.time()` pour l'horloge, `memcard.*` pour le stockage (chapitre 14), `print(x, y, v)` pour la sortie et pour afficher une valeur, le débogueur v32sim pour les traces de pile et les points d'arrêt, `--#include` au lieu de `package`. |
| `require`, `dofile`, `load` | Utilisez `--#include "file.lua"`, une insertion à la compilation (chapitre 15). |
| `__add`, `__eq`, `__lt`, `__concat`, ... | Utilisez des méthodes nommées. |
| `("%d"):format(x)` | Une erreur de compilation quand le receveur est un littéral chaîne ; utilisez `string.format("%d", x)`. |
| `collectgarbage()` | Une erreur de compilation sauf si le programme est compilé avec `--gc marksweep` ; voir le [chapitre 13](13-memory-and-arenas.fr.md#le-ramasse-miettes----gc-marksweep). |

Les lectures des bibliothèques `os`, `io`, `coroutine`, `debug`, `utf8` et `package`
sont des erreurs de compilation, avec un message qui nomme le remplaçant (celles de `debug`,
`utf8` et `package` sont nouvelles dans v32lua `20261128-dev` ; avant, elles
se compilaient et échouaient à l'exécution) :

```text
[Semantic Error] on line 3: 'os.time' is not supported: v32lua has no 'os' library (there is no operating system on the console: for the clock use system.time() / system.date() or ioports.tim.*, for the frame count system.frames()). A program that defines its own 'os' table is not affected
[Semantic Error] on line 3: 'io.write' is not supported: v32lua has no 'io' library (there are no files or standard streams: draw text with print(x, y, text), persistent data goes through the memory card (memcard.*)). A program that defines its own 'io' table is not affected
[Semantic Error] on line 3: 'coroutine.create' is not supported: v32lua has no 'coroutine' library (coroutines are not implemented: use a state variable that is updated every frame (or a closure that keeps its own state)). A program that defines its own 'coroutine' table is not affected
[Semantic Error] on line 3: 'debug.traceback' is not supported: v32lua has no 'debug' library (for tracebacks and breakpoints use the v32sim debugger, for arena escapes build with --gc-check, to show a value use print(x, y, value)). A program that defines its own 'debug' table is not affected
[Semantic Error] on line 2: 'utf8.len' is not supported: v32lua has no 'utf8' library (strings are plain bytes, one per character: use string.byte, string.sub and # instead). A program that defines its own 'utf8' table is not affected
[Semantic Error] on line 2: 'package.path' is not supported: v32lua has no 'package' library (there are no modules: use --#include "file.lua" to paste a file in before compiling). A program that defines its own 'package' table is not affected
[Semantic Error] on line 3: string method ':format()' is not supported (the string methods are len, sub, upper, lower, rep, byte, find, reverse and gsub); use string.format(fmt, ...) instead of (fmt):format(...)
```

Toute lecture compte, pas seulement les appels : `if os then` donne la même erreur
(`'os' is not supported: ...`), vous ne pouvez donc pas tester la présence de la bibliothèque. Deux
limites à connaître :

- Un programme qui définit son propre `os`, `io`, `coroutine`, `debug`, `utf8` ou `package` n'est pas
  concerné : une affectation à une globale de ce nom, ou une locale ou un
  paramètre portant ce nom, en fait votre table (`os = { time = ... }` puis
  `os.time()` se compile).
- La vérification des méthodes de chaîne ne s'applique qu'à un receveur **littéral
  chaîne**, `("%d"):format(x)`. `s:format(x)` sur une variable se compile toujours,
  et arrête la cartouche à l'exécution sur l'écran rouge `V32LUA PANIC`
  (`RUNTIME ERROR: ATTEMPT TO INDEX A NON-TABLE VALUE`) ; écrivez
  `string.format(s, x)`. Les autres noms pointés inconnus (un
  `bogus.thing()` mal orthographié) ne sont pas diagnostiqués non plus : ils sont compilés en une recherche
  dans une table globale qui n'existe pas, et finissent sur le même écran de
  panique quand ils s'exécutent.

`print` n'est pas non plus le `print` de Lua : il prend d'abord la position à l'écran,
`print(x, y, value)`, et dessine avec la police du BIOS (chapitre 7). Il n'y a
ni `printf` ni sortie standard.

## Intrinsèques : les noms que reconnaît le compilateur

Un **intrinsèque** est un nom que le compilateur transforme en instructions en ligne
ou en appel à une routine intégrée, sans fonction ni table Lua derrière.
Les grandes familles sont :

| Famille | Exemples | Devient |
|---|---|---|
| `ioports.*` | `ioports.gpu.x`, `ioports.inp.left`, `ioports.spu.volume` | Une instruction `IN`/`OUT` par lecture ou écriture (plus une conversion flottant/entier) |
| `system.*` | `system.wait()`, `system.frames`, `system.cycles` | `WAIT`, `HLT`, lectures des ports du minuteur |
| graphisme | `spr`, `rect`, `rectfill`, `print`, `rgba`, `color`, `hex` | Séquences GPU en ligne ou routine intégrée |
| entrées | `btn`, `btnp`, `key`, `keyp`, `kbd.*`, `mouse`, `mouse.*` | Lectures de ports (et un peu d'état) |
| son | `music.*`, `sfx.*` | Séquences `OUT` linéaires quand les arguments sont connus à la compilation |
| données | `tilemap.*`, `memcard.*`, `arena.*` | Routines intégrées |
| `math.*`, `string.*`, `table.*` | `math.floor`, `string.sub`, ... | Instructions en ligne ou routines d'exécution |

La référence de chacun se trouve dans [api/native-api.md](api/native-api.fr.md) et dans le fichier
amont
[API.md](https://github.com/wedge1020/v32lua/blob/main/doc/API.md). Ce
qu'il faut savoir ici, ce sont les conséquences de cette idée :

* **Les fautes de frappe sont détectées.** Une catégorie ou une propriété `ioports` inconnue est une
  erreur de compilation qui liste les noms valides. Écrire dans un port en lecture seule
  ou lire un port en écriture seule est aussi une erreur.
* **Ils sont résolus par leur nom, à la compilation.** `ioports.gpu.x` n'est pas
  une recherche dans une table, et il n'existe pas de table `ioports` derrière ce nom que l'on pourrait passer
  de main en main. N'essayez pas de créer un alias d'un préfixe avec `local g = ioports.gpu`
  (le compilateur ne vous en empêche pas, mais rien de réel n'est stocké) ; écrivez toujours
  le chemin complet. De même, les *alias* de music/sfx sont des noms,
  pas des valeurs (`play = music.play` fait de `play(...)` un alias, mais vous
  ne pouvez pas mettre `music.play` dans une table ni le passer à une fonction).
* **Votre propre fonction l'emporte.** Définir une fonction du même nom
  *remplace* l'intrinsèque. C'est voulu, pour porter du code et pour
  modifier un comportement :
  ```lua
  function spr(id, x, y)      -- désormais, chaque spr(...) appelle celle-ci
      print(x, y, id)
  end
  ```
  Il en va de même pour `rgba`, `color`, `rect`, `rectfill`, `mouse`, `kbd`
  et les autres. Le revers de la médaille est le conflit accidentel : si vous nommez une
  fonction ou une variable globale `rect`, `color`, `btn` ou `spr` pour vos
  propres besoins, vous venez de désactiver la fonction intégrée. Choisissez d'autres noms
  (`draw_rect`, `tint`) sauf si c'est voulu.
* **L'API active compte.** Les noms ci-dessus sont ceux de l'API *native*
  de Vircon32. Avec `--#api "pico8"` ou `--#api "tic80"`, `spr`, `btn`,
  `print`, `rect` et d'autres deviennent à la place les fonctions de cette console (voir
  [api/pico8-api.md](api/pico8-api.fr.md) et
  [api/tic80-api.md](api/tic80-api.fr.md)).

## Mots de couleur bruts et la mise en garde sur nil

Les couleurs sont des mots de 32 bits dans l'ordre `0xAABBGGRR` (chapitre 7). `rgba()`,
`color()` et `hex()` renvoient le *mot brut*, pas un nombre Lua. Un mot
brut dont les bits de poids fort se trouvent égaux à l'une des étiquettes du langage **est**
cette valeur pour le reste du programme : `rgba(0, 0, 192, 255)` vaut
`0xFFC00000`, c'est-à-dire `nil`, et tout ce qui a la forme `0xFF8xxxxx`
ressemble à une table.

Passer un tel mot directement à un appel ou à un port (`spr(...)`,
`ioports.gpu.multiply = rgba(...)`) est toujours sûr, car il est seulement
copié. Les ennuis commencent quand vous le *stockez ou le testez* :

```lua
local c = rgba(0, 0, 192, 255)   -- c se lit comme nil !
if c then ... end                -- prend la branche fausse
colors[1] = c                    -- valeur nil : supprime la clé
```

L'idiome sûr consiste à garder les **composantes** (trois ou quatre simples
nombres) et à appeler `rgba()` là où vous dessinez. Si vous avez besoin d'une table de
couleurs, stockez les couleurs empaquetées comme des *nombres* en décimal ou en hexadécimal et encadrez chaque
utilisation par `color(n)` ; les détails et la limite de précision de 24 bits du float32 sont au
chapitre 7.

## Bizarreries du compilateur à connaître

* **Les points d'entrée sont obligatoires.** Un programme a besoin de `main()` ou de
  `game_loop()` ; sans l'un d'eux, c'est une erreur de compilation. Si les deux existent,
  `main()` s'exécute et `game_loop()` n'est jamais appelée.
* **`print` prend d'abord `x, y`.** `print(10, 10, "hi")`.
* **Un avertissement n'est pas une erreur.** Une `main()` sans `system.wait()` ni
  `ioports.gpu.sync()` provoque un avertissement sémantique : sans `WAIT`, le
  programme file à travers les trames ou s'arrête.
* **Organisation fixe.** La page de ROM du programme est limitée : le code des fonctions doit
  tenir dans les 2M premiers mots, et les chaînes et données dans les 4M premiers mots
  de la ROM du programme. Les textures et les sons ne comptent pas. Vous n'atteindrez pas cette limite dans un jeu
  normal ; le code de démarrage la vérifie et affiche un écran
  `CART ERROR` si vous la dépassez.
* **Pas de type entier.** `3` et `3.0` sont le même nombre. Les clés de table
  `1` et `1.0` sont la même clé. (En [mode
  entier](16-advanced-features.fr.md#mode-entier---int), il n'y a que des entiers,
  plus les flottants que vous demandez.)
* **RAM réservée.** L'adresse 0 est le pointeur de tas, 1 et 2 sont des zones de travail,
  les globales commencent à 3. Vous n'y touchez jamais, sauf si vous écrivez de l'assembleur
  (chapitre 16).
* **Des avertissements que vous pouvez faire taire.** `-w` supprime tous les avertissements ; il vaut
  mieux les lire une fois que les cacher.

## Un mot sur la mémoire

Par défaut, le tas est un **allocateur à pointeur incrémental sans ramasse-miettes** :
chaque table, chaîne d'exécution et fermeture que vous créez reste jusqu'à ce que la
console soit réinitialisée. L'environnement d'exécution réutilise bien les blocs qu'abandonne une table
qui grandit, mais une table morte n'est jamais recyclée.

La conséquence pour le style est simple : allouez dans `init()` ou au chargement
d'un niveau, réutilisez les objets dans la boucle de trame, et ne construisez pas de chaînes ni de
tables à chaque trame. Si vous avez besoin de données temporaires par trame, le mode facultatif
`--gc arena` vous permet de marquer le tas, d'allouer librement, et de libérer
tout ce qui suit la marque en une étape. L'autre mode facultatif, `--gc
marksweep`, est un ramasse-miettes : il n'exige aucune modification du programme et
coûte une pause de temps en temps. Tout cela, avec les chiffres, l'API `arena.*`,
`collectgarbage()` et l'aide au débogage `--gc-check`, se trouve au
[chapitre 13](13-memory-and-arenas.fr.md).

## Assembler le tout

[`examples/ch05-lua-tour/lua_tour.lua`](examples/ch05-lua-tour/lua_tour.lua)
est un programme purement textuel, sans ressources, qui met en œuvre les éléments ci-dessus :
division entière et modulo sur des négatifs, division par zéro, la limite de précision
de 2^24, ajouts en fin de table et `ipairs`/`pairs`, un compteur par fermeture,
une minuscule classe `Vec` avec `__index`, des arguments variables rassemblés dans une table, et
`string.format`. Il construit ses lignes de sortie une seule fois, avant la boucle
de trame, et la boucle ne fait que les afficher, ce qui est le schéma économe en mémoire
décrit plus haut. Il se compile tel quel :

```sh
v32lua --no-build-scripts -o obj/lua_tour.asm lua_tour.lua
```

<details>
<summary>Listing : lua_tour.lua</summary>

```lua
--#title "Lua tour"
--#version "1.0"

-- nombres ----------------------------------------------------------------
local function numbers()
    local a = 7 // 2          --  3  division entière par défaut
    local b = -7 // 2         -- -4  arrondit vers moins l'infini
    local c = -7 % 3          --  2  le résultat prend le signe du diviseur
    local d = 5 / 0           -- un énorme nombre fini, pas une erreur
    local e = 5 % 0           --  0
    local big = 16777216 + 1  -- 16777216 : un float32 ne peut pas contenir 2^24 + 1
    return a, b, c, d, e, big
end

-- tables -----------------------------------------------------------------
local function tables()
    local list = {10, 20, 30}
    list[#list + 1] = 40              -- ajout en fin
    local sum = 0
    for i, v in ipairs(list) do sum = sum + v end
    local pos = {x = 3, y = 4}
    local n = 0
    for k, v in pairs(pos) do n = n + 1 end
    return sum, n, #list
end

-- fermetures et upvalues ---------------------------------------------------
local function counter()
    local n = 0
    return function()
        n = n + 1
        return n
    end
end

-- métatables : une minuscule classe ------------------------------------------
Vec = {}
Vec.__index = Vec
function Vec.new(x, y) return setmetatable({x = x, y = y}, Vec) end
function Vec:len2() return self.x * self.x + self.y * self.y end

-- arguments variables sans select() -----------------------------------------
local function sum_all(...)
    local t = {...}
    local s = 0
    for i = 1, #t do s = s + t[i] end
    return s
end

function main()
    local a, b, c, d, e, big = numbers()
    local s, n, len = tables()
    local next_id = counter()
    next_id()
    next_id()
    local v = Vec.new(3, 4)

    -- Construire chaque ligne de texte UNE SEULE FOIS (la concaténation alloue).
    local lines = {}
    local function row(text) lines[#lines + 1] = text end
    row("7 // 2 = " .. a .. ", -7 // 2 = " .. b .. ", -7 % 3 = " .. c)
    row("5 / 0 = " .. d)
    row("5 % 0 = " .. e .. ", 2^24 + 1 = " .. big)
    row("sum " .. s .. ", pairs " .. n .. ", # " .. len)
    row("counter " .. next_id() .. ", len2 " .. v:len2())
    row("sum_all " .. sum_all(1, 2, 3, 4))
    row(string.format("%5.2f|%04d|%s|%x", 3.14159, 42, "hi", 255))

    while true do
        ioports.gpu.clear(0, 0, 48)
        for i = 1, #lines do
            print(10, i * 20 - 10, lines[i])   -- dessiner une chaîne déjà prête ne coûte rien
        end
        system.wait()
    end
end
```

</details>

Résultat attendu : sept
lignes de texte sur fond bleu foncé. La première affiche `3`, `-4` et
`2` ; la troisième affiche `0` et `16777216` ; la quatrième `100`, `2`, `4` ;
la cinquième `3` et `25` ; la sixième `10`.

---

← [4. La chaîne de compilation](04-build-pipeline.fr.md) · [Index](README.fr.md) · [6. Boucle de jeu et timing](06-game-loop-and-timing.fr.md) →
