[English](16-advanced-features.md) | [Español](16-advanced-features.es.md) | **Français**

# 16. Fonctionnalités avancées

Le dernier chapitre du guide rassemble les outils vers lesquels on se tourne une
fois qu'un jeu fonctionne et qu'on veut mieux le comprendre, le déboguer, le
rendre plus rapide, ou pousser le compilateur au-delà de son chemin habituel :
l'assembleur en ligne, les outils de débogage, l'optimiseur `v32opt`, le mode
entier, les compilations BIOS, les options de remplacement de fonctions,
l'interopérabilité C prévue, des habitudes de performance fondées sur ce que le
compilateur génère réellement, la représentation des valeurs, et les limites
qu'il faut connaître.

Il décrit v32lua `20270101-release`. Plusieurs de ces domaines évoluent vite ; là où
le comportement est susceptible de changer, le texte précise « au moment de la
rédaction ».

## Sommaire

- [Assembleur en ligne](#assembleur-en-ligne)
- [Débogage](#débogage)
- [L'optimiseur v32opt](#loptimiseur-v32opt)
- [Mode entier (`--int`)](#mode-entier---int)
- [Compilations BIOS](#compilations-bios)
- [`--skip-fn` et `--hook-fn`](#--skip-fn-et---hook-fn)
- [Interopérabilité C (V32FFI)](#interopérabilité-c-v32ffi)
- [Conseils de performance](#conseils-de-performance)
- [Le NaN-boxing, avec un peu de détail](#le-nan-boxing-avec-un-peu-de-détail)
- [Limites et feuille de route](#limites-et-feuille-de-route)

## Assembleur en ligne

Il arrive qu'on ait besoin d'une instruction que le langage ne sait pas nommer,
ou qu'on veuille regarder quelque chose que l'environnement d'exécution garde
pour lui. v32lua vous permet d'insérer de l'assembleur Vircon32 directement dans
une fonction. Il existe deux formes.

| | `__asm__("...")` | `__rawasm__("...")` |
| --- | --- | --- |
| Substitution | `{name}` devient l'opérande mémoire de la variable | idem |
| Registres | les registres généraux vivants sont sauvegardés avant et restaurés après | rien n'est sauvegardé |
| `SP` et `BP` | sauvegardés et restaurés | rien n'est fait pour vous |
| Usage typique | quelques instructions qui lisent ou écrivent vos variables | étiquettes, sauts, routines entières ; bancs de test |

Les deux prennent **un littéral de chaîne** (écrivez les sauts de ligne `\n`), et
non une expression.

### `__asm__`

```lua
total = 0

function add_one_and_a_half(x)
    __asm__("MOV R0, {x}\nFADD R0, 1.5\nMOV {x}, R0")
    return x
end
```

Chaque `{name}` est remplacé à la compilation par l'opérande qui contient la
variable :

| Variable | Devient |
| --- | --- |
| une globale | `[var_name]` |
| une locale | `[BP - n]` |
| un paramètre | `[BP + n]` |

Une locale capturée par une fermeture contient un *pointeur vers sa boîte*, et
non la valeur ; `{name}` désigne alors ce pointeur de boîte.

Ce que « sauvegardé » veut dire exactement (lu dans le compilateur, et visible
dans l'assembleur généré) : avant votre code, le compilateur range `SP`, `BP` et
chaque registre général **actuellement vivant dans son allocateur de
registres** dans des mots de RAM fixes (`var_asm_snap_sp`, `_bp`, `_r0`,
`_r1`, ...) ; après votre code, il les recharge. Conséquences :

* **Tout ce que vous laissez dans un registre est perdu** à la fin du bloc.
  Récupérez les résultats en les écrivant dans une variable avec `{name}`, comme
  dans l'exemple, et non en les laissant dans `R0`.
* Cela protège contre les *accidents*, pas contre les erreurs : écrire à une
  mauvaise adresse, des `PUSH`/`POP` déséquilibrés (le pointeur de pile est
  restauré pour vous, mais votre code s'est exécuté entre-temps avec le mauvais),
  ou toucher à `R14`/`R15` (`BP`/`SP`) restent votre affaire.
* Les mots de l'instantané sont des globales partagées, donc le bloc n'est pas
  réentrant : ne rappelez pas du Lua depuis l'intérieur de l'asm.
* Les valeurs que vous lisez sont **encapsulées** (*boxed*). Un nombre est un
  simple float32, donc `FADD` agit directement dessus, mais une table, une chaîne
  ou une fonction est un mot NaN-boxé (voir [plus bas](#le-nan-boxing-avec-un-peu-de-détail)).
  Les instructions matérielles sur les entiers demandent `CFI` pour convertir un
  nombre Lua, et `CIF` pour revenir en arrière.

Le programme complet
[`examples/ch16-advanced/asm_demo.lua`](examples/ch16-advanced/asm_demo.lua)
montre un paramètre, une globale et une boucle `main()` :

<details>
<summary>asm_demo.lua</summary>

```lua
--#title "Ch16: inline assembly"

total = 0

-- {name} est remplacé par l'opérande mémoire de la variable : [BP+n] pour un
-- paramètre, [BP-n] pour une locale, [var_name] pour une globale.
function add_one_and_a_half(x)
    __asm__("MOV R0, {x}\nFADD R0, 1.5\nMOV {x}, R0")
    return x
end

function bump_total()
    __asm__("MOV R0, {total}\nFADD R0, 1\nMOV {total}, R0")
end

function main()
    local v = 2
    while true do
        v = add_one_and_a_half(v)
        bump_total()
        ioports.gpu.clear("black")
        print(8, 8, v)
        print(8, 24, total)
        system.wait()
    end
end
```

</details>

Une fonction qui contient de l'assembleur en ligne perd aussi certaines
indications pour l'optimiseur (la ligne `;@fn ... returns=N` n'est écrite que
pour les fonctions sans asm), si bien que l'optimiseur la traite avec plus de
prudence.

### Regarder l'environnement d'exécution : un exemple d'usage

L'état propre de l'environnement d'exécution est adressable par son nom en
assembleur : `HEAP_POINTER` est le mot 0 de la RAM, le sommet du tas. Le lire
depuis Lua (ceci compile, et c'est la façon la plus rapide de surveiller le tas
dans une compilation en mode par défaut) :

```lua
heap_top = 0
function main()
    while true do
        __asm__("MOV R0, [HEAP_POINTER]\nCIF R0\nMOV {heap_top}, R0")
        ioports.gpu.clear("black")
        print(8, 8, heap_top)
        system.wait()
    end
end
```

`CIF R0` convertit le mot brut en flottant pour que Lua puisse l'utiliser comme
un nombre (le sommet du tas est inférieur à 2^22, donc la valeur est exacte). Les
autres noms `%define` que le compilateur écrit en tête du fichier `.asm`
(`HEAP_START`, `RET_COUNT`, `FREE_MASK`, `ARENA_FLOOR`, avec le ramasse-miettes
`GC_LIVE` et `GC_COUNT`, ...) sont accessibles de la même façon ;
lisez votre propre `.asm` pour les voir.

### `__rawasm__`

`__rawasm__` recopie la chaîne dans la sortie **telle quelle** : pas
d'instantané, pas de restauration. Utilisez-le quand il vous faut des étiquettes
ou des sauts, ou quand vous testez le compilateur. Les tests unitaires du
compilateur lui-même sont écrits comme un `main()` enveloppant une suite de blocs
`__rawasm__` avec des étiquettes sur lesquelles s'arrêter sous v32sim.

> [!WARNING]
> `__rawasm__` n'est pas protégé. Un piège courant est
> `__rawasm__("WAIT")` pour attendre une trame : il court-circuite la
> comptabilité que `system.wait()` et `game_loop()` font autour d'une trame (par
> exemple l'état par trame dont dépendent `btnp()` et les lecteurs de clavier et
> de souris), si bien que les entrées peuvent sembler bloquées. Utilisez
> `system.wait()`.

### Quand l'utiliser

Presque jamais, et c'est la bonne réponse. Les écritures sur les ports sont déjà
gratuites (`ioports.gpu.x = v` est un simple `OUT` ; voir
[Conseils de performance](#conseils-de-performance)), et les intrinsèques du compilateur
couvrent le matériel. Les usages raisonnables sont la lecture d'un mot de
l'environnement d'exécution que le langage ne peut pas atteindre (ci-dessus), une
instruction sans équivalent en Lua, et les expériences pour apprendre la machine.

Le langage d'assemblage lui-même, le jeu d'instructions et la convention d'appel
sont décrits dans la [référence de l'assembleur](../asmref.fr.md) : voir les
[catégories d'instructions](../asmref.fr.md#jeu-dinstructions-vircon32--vue-par-catégorie),
la [vue détaillée](../asmref.fr.md#jeu-dinstructions-vircon32--vue-détaillée),
les [registres](../asmref.fr.md#registres-de-vircon32) et la
[convention d'appel](../asmref.fr.md#convention-dappel). Les spécificités de
v32lua (ce qu'attend le code généré : les valeurs dans `R0`, les valeurs de
retour supplémentaires dans `R2`/`R3`, `RET_COUNT`, `MV_BUF`) se trouvent dans
[`doc/DEBUGGING.md`](https://github.com/wedge1020/v32lua/blob/main/doc/DEBUGGING.md).

## Débogage

Il n'y a ni `pcall`, ni `error`, ni console interactive sur la cartouche.
Déboguer un programme Vircon32 se résume à quatre choses : l'affichage à
l'écran, les écrans de panique, la lecture de l'assembleur généré, et l'exécution
sous **v32sim**, un simulateur et débogueur en mode texte.

### Affichage à l'écran

`print(x, y, value)` dessine n'importe quel nombre ou chaîne, ce qui suffit
souvent. Dessinez dans un coin la valeur qui vous paraît suspecte.
`system.cycles()` (les cycles consommés jusqu'ici dans la trame ; lisez-le juste
avant `system.wait()`) et `ioports.gpu.pixels` (le budget de pixels restant pour
la trame) vous indiquent le poids d'une trame.

### Écrans de panique

Quand l'environnement d'exécution rencontre une erreur, il efface l'écran en
rouge sombre, affiche `V32LUA PANIC` et un message, puis attend indéfiniment :

| Message | Cause |
| --- | --- |
| `RUNTIME ERROR: ATTEMPT TO CALL A NON-FUNCTION VALUE` | appel de quelque chose qui n'est pas une fonction (souvent `nil` : un nom mal orthographié ou un champ jamais affecté) |
| `RUNTIME ERROR: ATTEMPT TO INDEX A NON-TABLE VALUE` | `x.field` ou `x[i]` où `x` n'est pas une table (souvent `nil`) |
| `RUNTIME ERROR: 'FOR' INITIAL VALUE / LIMIT / STEP MUST BE A NUMBER` | une borne de `for` numérique qui n'est pas un nombre |
| `RUNTIME ERROR: OUT OF MEMORY -- HEAP WORDS USED:` | le tas a rejoint la pile ; voir le [chapitre 13](13-memory-and-arenas.fr.md#manquer-de-mémoire) |
| `ARENA ERROR: ...` | mauvaise utilisation de `arena.*`, ou `--gc-check` a détecté une référence pendante ; voir le [chapitre 13](13-memory-and-arenas.fr.md) |
| `RUNTIME ERROR: memcard.title() MUST BE STRING OR INDEXED TABLE` | un mauvais argument passé à `memcard.title` |
| `CART ERROR: PROGRAM CODE EXCEEDS 2M ROM WORDS` / `PROGRAM DATA EXCEEDS 4M ROM WORDS` | le programme est trop gros pour la représentation des valeurs ; voir [plus bas](#limites-et-feuille-de-route) |

Les erreurs que le **CPU** lève lui-même (un mauvais accès mémoire, une division
entière ou flottante par zéro, etc. ; voir la
[table des erreurs](../asmref.fr.md#codes-derreur-du-cpu)) sont signalées par l'écran de
défaillance système du BIOS, et non par v32lua. v32lua évite la plupart d'entre
elles : par exemple `x / 0` donne un grand nombre fini au lieu de provoquer une
faute.

### Lire l'assembleur généré

`v32lua` écrit `game.asm`, et il est lisible. Quelques repères utiles :

* `__function_NAME:` est le code d'une fonction globale ; `%define
  func_NAME` et `%define var_NAME` en tête du fichier donnent le mot de RAM de
  chaque valeur de fonction globale et de chaque variable globale.
* `__global_scope_initialization:` est le code de démarrage (les instructions de
  premier niveau s'exécutent ici, dans l'ordre) avant `init()` et la boucle.
* Les routines de l'environnement d'exécution s'appellent `__builtin_*` et
  `__*` ; elles sont ajoutées après votre code, et seules celles que votre
  programme peut atteindre sont conservées (depuis `20261213-dev`). Un
  commentaire au-dessus indique combien. `--no-runtime-trim` les garde toutes,
  pour la lecture.
* Avec `-g`, chaque ligne source est marquée par un commentaire
  `;@src FILE:LINE`, ce qui permet de retrouver les instructions d'une ligne de
  Lua.

[`doc/DEBUGGING.md`](https://github.com/wedge1020/v32lua/blob/main/doc/DEBUGGING.md)
documente en détail les tables, l'usage des registres et les routines.

### `-g` et le débogage au niveau source

```sh
v32lua -g -o obj/game.asm game.lua
```

écrit l'assembleur **et** `obj/game.asm.debug`, une correspondance entre les
lignes d'assembleur et le fichier, la ligne et la fonction Lua
(`asmfile,asmline,luafile,lualine,function`). Assemblez avec l'option `-g` de
l'assembleur (`assemble -g program obj/game.asm`, ce que lance le `Make.sh`
généré quand vous avez compilé avec `-g` ; ou `v32as -g obj/game.asm -o
obj/game.vbin`), qui produit `obj/game.vbin.debug` (et, avec `v32as`,
`obj/game.vbin.vars`). `v32sim` cherche ce fichier à côté de la cartouche (ainsi
que dans `obj/`, `../obj/` et `--debug-dir`) et vous offre un débogage **au
niveau source**.

```mermaid
flowchart LR
    L["game.lua"] -->|"v32lua -g"| A["game.asm + game.asm.debug"]
    A -->|"assemble -g program"| V["game.vbin + game.vbin.debug"]
    V -->|packrom| C["game.v32"]
    C --> S["v32sim -L src --source game.v32"]
```

[v32sim](https://github.com/wedge1020/v32sim) est un débogueur et simulateur en
mode texte pour toute la console : il exécute le CPU pas à pas, affiche les
registres, la mémoire et les ports d'E/S, pose des points d'arrêt et des points
de surveillance (*watchpoints*), profile, et rend l'écran dans un PNG
(`screenshot`). Il n'a pas de fenêtre et ne joue aucun son, mais il modélise la
machine d'assez près pour tester des cartouches, et il peut s'exécuter sans
surveillance à partir de fichiers de commandes. Les parties dont vous vous
servirez le plus avec Lua :

```sh
v32sim -L src --source bin/game.v32        # lignes source affichées à chaque arrêt
```

| À l'invite | Effet |
| --- | --- |
| `break game.lua:42`, `break update_ball` | point d'arrêt sur une ligne ou une fonction Lua |
| `step`, `next`, `finish`, `until` | dans les modes source, par ligne Lua : dans un appel, par-dessus un appel, jusqu'au retour, au-delà d'une boucle |
| `bt`, `up`, `down`, `frame N` | la pile d'appels, avec les noms de fonctions et les lignes Lua |
| `list` | dix lignes de source autour de la ligne courante |
| `locals`, `print NAME` | les variables du cadre sélectionné, avec leurs valeurs |
| `print/s ADDR`, `x/s ADDR` | affiche des mots sous forme de texte (les chaînes occupent un mot par caractère) ; en mode Lua (`-L lua`), les chaînes étiquetées sont décapsulées |
| `--heap=obj/game.asm` | la surveillance du tas décrite au [chapitre 13](13-memory-and-arenas.fr.md#mesurer-le-tas) |
| `-M card.memc` | un fichier de carte mémoire, pour tester les sauvegardes ([chapitre 14](14-tilemaps-and-saves.fr.md#tester-les-sauvegardes)) |

Une vraie session, sur `examples/ch06-game-loop/dodge.lua` compilé avec
`v32lua -g`, assemblé avec `v32as -g` et empaqueté (saisie à l'invite
`v32sim>`, ici envoyée par un tube ; `v32sim -B StandardBios.v32 -L src
--source bin/dodge.v32`) :

```text
v32sim> break dodge.lua:60
[break] 0x20000360 (dodge.lua:60 in update_title)
v32sim> continue
[breakpoint] triggered on 0x20000360 (dodge.lua:60 in update_title)
  LUA dodge.lua:60:     if btnp(4) or btnp(5) then start_game() end
v32sim> bt
#0  update_title (dodge.lua:60)
#1  game_loop (dodge.lua:112)  [0x20000BC2]
#2  ?? [0x20000022]
#3  ?? [0x10000008]
v32sim> list
     56	    end
     57	end
     58	
     59	local function update_title()
=>   60	    if btnp(4) or btnp(5) then start_game() end
     61	end
v32sim> locals
SW = 640.0000    (lua, @0x0000007B, global)
SH = 360.0000    (lua, @0x0000007C, global)
...
```

(Les commandes sont saisies à l'invite ; les numéros de ligne sont ceux de
l'exemple.) `break`, `bt` et `list` fonctionnent avec le seul fichier
`.vbin.debug`, que l'outil officiel `assemble -g program` écrit. `locals` a
besoin du fichier `.vbin.vars`, que seul **`v32as -g`** écrit (à partir des
lignes `;@var` et `;@scope` qu'émet `v32lua -g`) : avec l'`assemble` officiel,
il répond `No locals.`, et avec une cartouche sans aucun fichier vars il indique
`no local variable information is loaded`. Une locale que l'optimiseur a placée
dans un registre est affichée depuis ce registre, ou comme `<optimized out>`. La
syntaxe exacte des commandes et des options se trouve dans le
[README de v32sim](https://github.com/wedge1020/v32sim) (et `man v32sim`) ;
elle a évolué rapidement, vérifiez-la donc pour votre version. Un fichier de
commandes (`-C FILE`) fait la même chose qu'envoyer les commandes par un tube,
`continue` et `run N` compris, depuis v32sim `20261128-dev` : avec les commandes
`break dodge.lua:60`, `continue`, `bt` et `quit` dans `t.cmd`, `v32sim -B StandardBios.v32
-L src --fast -q --source -C t.cmd bin/dodge.v32 </dev/null` s'est arrêté au
point d'arrêt et a affiché la même pile d'appels que ci-dessus. (Les versions
plus anciennes réexécutaient tout le fichier depuis le début au premier
`continue`, si bien que le point d'arrêt n'était jamais atteint ; si vous devez
utiliser l'une d'elles, envoyez les commandes par un tube.)

> [!TIP]
> Déboguez la compilation **non optimisée**. Après `v32opt -O2` et au-delà, les
> locales vivent dans des registres et l'avancée ligne par ligne saute dans tous
> les sens.

## L'optimiseur v32opt

`v32lua` émet volontairement un assembleur simple et laisse l'optimisation à un
outil séparé, [`v32opt`](https://github.com/wedge1020/v32opt), un optimiseur
d'assembleur Vircon32 généraliste à passes multiples qui sert aussi le
compilateur C et l'assembleur écrit à la main. Il lit `game.asm`, écrit un
meilleur `gameOpt.asm`, et se place entre la compilation et l'assemblage :

```mermaid
flowchart LR
    L["game.lua"] -->|v32lua| A["game.asm + game.xml + gameOpt.xml"]
    A --> P["assemble + packrom game.xml : game.v32"]
    A -->|"v32opt -L lua -O3"| O["gameOpt.asm"]
    O --> Q["assemble + packrom gameOpt.xml : gameOpt.v32"]
```

```sh
v32opt -L lua -O3 -o obj/gameOpt.asm obj/game.asm
assemble -o obj/gameOpt.vbin obj/gameOpt.asm
packrom obj/gameOpt.xml -o bin/gameOpt.v32
```

Ce qu'il faut savoir :

* **`-L lua`** active la prise en compte de la représentation des valeurs de
  v32lua : l'optimiseur ne « simplifiera » pas les idiomes d'étiquetage
  `BOXED_*` comme s'il s'agissait d'arithmétique ordinaire, et il peut supprimer
  des vérifications de type que le compilateur a prouvées redondantes.
  Passez-la toujours pour la sortie de v32lua.
* **Les niveaux.** `-O1` : passes locales à lucarne (*peephole*) ; `-O2` ajoute
  l'analyse globale (sous-expressions communes, code mort, repli des constantes,
  élimination du pointeur de cadre, maintien des locales et des variables de
  boucle dans des registres) ; `-O3` ajoute l'intégration en ligne (*inlining*)
  des fonctions et des passes sur les boucles (inversion, déroulage, repli des
  indices, réduction de force, sortie du travail répété hors des boucles) et,
  depuis v32opt `20261214-dev`, une copie des boucles sur les tables globales
  dont les vérifications de table ont été retirées. Les niveaux élevés
  agrandissent la ROM dans certains cas (déroulage, intégration en ligne) et
  rendent le programme plus difficile à déboguer. `-Os` est réservé à un niveau
  axé sur la taille, et vaut actuellement `-O3` sans les passes sur les boucles.
* **Le XML jumeau.** Pour chaque XML de cartouche, `v32lua` écrit aussi
  `<name>Opt.xml`, identique sauf que le binaire est `gameOpt.vbin` et que le
  titre se termine par ` [optimized]` (`--titleopt` ou `--#titleopt` le
  définit ; `--no-diff-opt-title` garde le même titre). C'est pourquoi
  `packrom obj/gameOpt.xml` ne demande aucune retouche. Voir le
  [chapitre 4](04-build-pipeline.fr.md).
* **Les `Make.sh` et `Make.bat` générés compilent les deux** cartouches quand
  `v32opt` est installé : `bin/game.v32` et `bin/gameOpt.v32`. Un échec dans
  les étapes optimisées n'est qu'un avertissement ; la cartouche normale est
  quand même construite. Testez les deux ; un programme qui ne fonctionne que non
  optimisé mérite un rapport de bogue pour `v32opt` (ou pour `v32lua`).
* **Les indications.** L'optimisation est meilleure parce que le compilateur lui
  transmet ce qu'il sait, sous forme de lignes de commentaire `;@` dans
  l'assembleur. Ce sont des commentaires, donc la cartouche assemblée est
  identique avec ou sans elles ; `--no-hints` les omet.

| Ligne d'indication | Signification |
| --- | --- |
| `;@hints 1 abi=caller-save lang=lua` | une fois en tête : convention d'appel et langage ; `num=int` est ajouté en [mode entier](#mode-entier---int) |
| `;@fn __function_f escapes=none` | aucune adresse de cadre n'est prise dans `f` (les locales peuvent donc vivre dans des registres) |
| `;@fn __function_f returns=N` | `f` renvoie au plus `N` valeurs (les appelants n'ont pas besoin de lire `R2`/`R3`) |
| `;@fn LABEL clobbers=R0,R6-R13` | les registres qu'une routine de l'environnement d'exécution peut modifier |
| `;@fn __malloc clobbers=... nonzero` | `__malloc` ne renvoie jamais 0 (le test de mémoire épuisée qui suit est du code mort) |
| `;@loop kind=for counter=... limit=... step=...` | les mots de cadre d'un `for` numérique et, s'ils sont connus, ses bornes constantes |
| `;@cold` / `;@cold {` ... `;@cold }` | un chemin lent rarement exécuté |
| `;@var ...`, `;@scope {`, `;@src FILE:LINE` | informations de débogage, écrites seulement avec `-g` |

La liste complète se trouve dans
[`doc/HINTS.md`](https://github.com/wedge1020/v32lua/blob/main/doc/HINTS.md) ;
le côté optimiseur (niveaux, passes individuelles, contrat des indications) est
décrit dans le [README de v32opt](https://github.com/wedge1020/v32opt) et son
`doc/hints.md`.

## Mode entier (`--int`)

Dans tous les chapitres jusqu'ici, un nombre est un flottant de 32 bits.
`v32lua --int` (ou l'indication `--#int`) compile tout le programme avec des
**entiers de 32 bits** à la place, et un flottant n'existe que là où le
programme en demande un. C'est une nouveauté de v32lua
`20261213-dev`, désactivée par défaut, et réservée à l'API native : les
programmes PICO-8 et TIC-80 ont besoin de nombres flottants et sont refusés.
`--float` sur la ligne de commande l'emporte sur l'indication.

Pourquoi vous pourriez le vouloir :

* **Les 32 bits comptent tous.** Le mode flottant est exact jusqu'à 2^24. Les
  entiers sont exacts de -2 147 483 648 à 2 130 706 431, et les opérateurs bit à
  bit ne perdent rien, donc les hachages, les champs compactés et les gros
  scores fonctionnent.
* **Le travail sur les entiers est plus rapide.** Additionner les 2 000 nombres
  d'une table a pris 88 000 cycles au lieu de 98 000, et une boucle de
  `s = s + (i & 7)` 48 000 au lieu de 88 000 (v32sim, sans optimisation).
* **Les [passages du ramasse-miettes](13-memory-and-arenas.fr.md#ce-que-coûte-une-collecte)
  sont plus courts** quand les données vivantes sont surtout des tableaux de
  nombres.

Pourquoi vous ne le voudriez pas : les mouvements fluides, les angles, les mises
à l'échelle et le volume sont des fractions, et ici il faut les demander une par
une.

### Ce qui change

| | Mode flottant | Mode entier |
| --- | --- | --- |
| `-7 / 2` | `-3.5` | `-3` : `/` tronque vers zéro, comme en C |
| `-7 // 2` | `-4` | `-4` |
| `-7 % 3` | `2` | `2` |
| `x / 0` | plus ou moins `math.huge` | `math.maxinteger`, ou `math.mininteger` quand `x` est négatif |
| `0xDEADBEEF & 0xFFFF` | `48896` (le littéral a été arrondi) | `48879` |
| `math.huge` | environ 3,4e15 | la même valeur que `math.maxinteger`, 2 130 706 431 |
| `collectgarbage("count")` | avec une partie fractionnaire | en Ko entiers |

### D'où viennent les flottants

Une valeur est un flottant quand c'est :

* un littéral flottant (`1.5`, `2.0`, `1e3`), ou `float(x)` ;
* le résultat de `math.sin`, `math.sqrt` et des autres fonctions flottantes,
  `math.pi`, ou `math.random()` sans argument ;
* une lecture sur un port flottant (`ioports.gpu.scaleX`, `ioports.gpu.angle`,
  `ioports.spu.volume`, ...) ;
* le résultat d'un calcul dont un opérande est flottant (`n * 0.5`) ;
* le contenu d'une **locale** à laquelle on a donné un flottant
  (`local speed = 1.5`), ou le compteur d'une boucle `for` dont une borne est
  flottante.

> [!WARNING]
> **Tout le reste tronque, sans prévenir.** Un flottant rangé dans une globale,
> une table, une locale entière, un argument ou une valeur de retour perd sa
> partie fractionnaire : avec `--int`, la globale `speed = 2.5` vaut `2`, et une
> fonction qui se termine par `return x * 0.5` renvoie `2` pour `5`. Un jeu
> écrit pour le mode flottant, comme le Pong de cette série avec son
> `SPEED_STEP = 0.4`, compile mais se comporte mal.

La réponse habituelle est la **virgule fixe** : gardez les positions et les
vitesses en seizièmes ou en 256es de pixel, sous forme d'entiers, et divisez au
moment de dessiner.

Quatre fonctions supplémentaires existent dans ce mode : `float(x)` fabrique un
flottant, `int(x)` en tronque un, `asint(x)` donne le motif binaire d'un
flottant sous forme d'entier, et `asfloat(n)` fait l'inverse.

[`examples/ch16-advanced/int_demo.lua`](examples/ch16-advanced/int_demo.lua)
montre les différences à l'écran. Supprimez la ligne `--#int` et recompilez pour
comparer :

<details>
<summary>int_demo.lua</summary>

```lua
--#title "Ch16: integer mode"
--#int

-- Avec --#int (ou v32lua --int), un nombre est un entier de 32 bits.  Un flottant
-- n'existe que là où le programme en demande un : ici, deux locales.

frames = 0                      -- une globale : toujours un entier dans ce mode
seven, two, three = -7, 2, 3
word = 0xDEADBEEF               -- les 32 bits sont tous conservés

function main()
    local x    = 100.0          -- une locale flottante garde sa partie fractionnaire
    local step = 1.5

    while true do
        frames = frames + 1
        x = x + step
        if x > 500 or x < 100 then step = -step end

        ioports.gpu.clear("black")
        rectfill(x, 200, x + 15, 215, rgba(255, 200, 0))

        print(8,   8, "-7 / 2")          -- / tronque vers zéro, comme en C
        print(120, 8, seven / two)
        print(8,   28, "-7 // 2")        -- // arrondit vers le bas
        print(120, 28, seven // two)
        print(8,   48, "-7 % 3")         -- % aussi
        print(120, 48, seven % three)
        print(8,   68, "LOW BITS")       -- 0xBEEF ; le mode flottant donne 48896
        print(120, 68, word & 0xFFFF)
        print(8,   88, "X")              -- affiché avec sa partie fractionnaire
        print(120, 88, x)
        print(8,   108, "FRAME")
        print(120, 108, frames)
        system.wait()
    end
end
```

</details>

### À savoir

* Les mots `0x7F000000` à `0x7FFFFFFF` contiennent les chaînes, les tables, les
  fonctions, `nil` et les booléens dans ce mode, donc un entier dans cette plage
  ne se relit pas comme un nombre. Un littéral dans cette plage provoque un
  avertissement. L'arithmétique boucle sur 32 bits et n'est pas vérifiée.
* Les fonctions de dessin, de son et d'entrée prennent vos entiers tels quels
  (exacts jusqu'à 2^24).
* L'assembleur en ligne voit des entiers, donc le `FADD` de
  [`asm_demo.lua`](#__asm__) serait faux ici : utilisez `IADD`, sans `CFI` ni
  `CIF`.
* `v32opt` reconnaît le mode de lui-même, grâce à `num=int` sur la ligne
  `;@hints`. Utilisez la version `20261214-dev` ou ultérieure : les plus
  anciennes cassent les boucles `for` entières. Ce qu'il fait du code entier est
  expliqué dans [la série
  v32opt](../v32opt/08-your-language.fr.md).

Les règles complètes se trouvent dans
[USAGE.md, section 8](https://github.com/wedge1020/v32lua/blob/main/doc/USAGE.md#8-integer-mode---int).

## Compilations BIOS

Le **BIOS** de Vircon32 est le programme que la console exécute avant votre
cartouche, et il peut être remplacé. `v32lua -b` construit un BIOS au lieu d'une
cartouche :

```sh
v32lua -b -o obj/mybios.asm mybios.lua
```

Les règles (vérifiées par le compilateur, qui signale toutes les violations d'un
coup) :

* le programme définit une `function error_handler()` sans paramètre, que la
  console exécute quand le CPU lève une erreur matérielle, en plus de `main()`
  (ou `game_loop()`) ;
* exactement **une** `--#texture` et exactement **un** `--#sound` : le `packrom`
  officiel refuse une définition de ROM de BIOS avec tout autre nombre, et depuis
  `20261128-dev` le compilateur le vérifie aussi, à la compilation :

  ```text
  Compiler Error: -b (BIOS) requires exactly one --#sound (found 0); packrom refuses a BIOS with no sound or with more than one
  ```

  (le même message pour `--#texture` ; les versions plus anciennes acceptaient
  un BIOS sans son et laissaient l'échec à `packrom`) ;
* l'API native vircon32 (pas `pico8` ni `tic80`).

La sortie commence par le vecteur d'erreur matérielle (`CALL
__function_error_handler`, `WAIT`, `HLT`) et utilise la **page BIOS** de
l'espace d'adressage, `0x10000000`, au lieu de la page de cartouche
`0x20000000` (la constante `V32_CART_PAGE` change en conséquence ; les décalages
à l'intérieur des boîtes NaN restent les mêmes). Le XML généré reçoit
`<rom type="bios" ...>`, et les scripts de compilation générés passent `-b` à
`v32lua` comme à `assemble` (et `--bios` à
[MEDIAtoVIRCON](04-build-pipeline.fr.md#autres-formats-de-médias--mediatovircon) pour
un son qu'il convertit).

[`examples/ch16-advanced/bios_demo.lua`](examples/ch16-advanced/bios_demo.lua)
est un programme minimal qui respecte les règles et se compile avec `-b`
(son unique texture est un motif provisoire de 16 x 16 et son unique son un
dixième de seconde de silence, tous deux créés par `make_assets.py`).
Cela sert surtout à ceux qui expérimentent avec le micrologiciel de la console ;
les jeux ordinaires n'en ont jamais besoin. (Voir la carte de la mémoire pour la
page BIOS dans la [référence matérielle](../asmref.fr.md#carte-de-la-mémoire-de-vircon32).)

## `--skip-fn` et `--hook-fn`

Deux options changent ce que fait une fonction **sans modifier sa source**.
Elles ont été ajoutées pour porter de grosses cartouches (par exemple une
cartouche TIC-80 dont le synthétiseur musical logiciel ne peut de toute façon
produire aucun son sur cette console), mais elles fonctionnent sur n'importe
quel programme, et chacune a une forme d'indication dans la source.

**`--skip-fn NAME[,NAME...]`** (indication `--#skip-fn NAME`) compile les
fonctions nommées avec un **corps vide**. Elles existent toujours et chaque
appel reste valide, mais elles ne font rien et renvoient `nil`. Les noms s'écrivent
comme dans la source : `f`, `obj.f` ou `obj:f`. L'option peut se répéter et
accepte des virgules ; l'indication accepte une liste séparée par des virgules
ou des espaces.

**`--hook-fn FN=HOOK`** (indication `--#hook-fn FN=HOOK`, répétable, séparée
par des virgules) insère, en tête du corps de `FN`,

```lua
if HOOK(<FN's parameters>) then return end
```

si bien que `HOOK` voit chaque appel avec les mêmes arguments, et que lorsqu'il
renvoie `true` il **prend l'appel à son compte** et le corps de `FN` est sauté.
Toute autre valeur de retour laisse `FN` s'exécuter normalement. Les noms
`Obj.method` fonctionnent de la même façon.

```lua
--#skip-fn expensive_effect
--#hook-fn draw_hud=my_hud_hook

function expensive_effect(t) ... end   -- compilée comme : function expensive_effect(t) end

function my_hud_hook(label)            -- appelée en premier, avec l'argument de draw_hud
    return label == "HIDE"             -- true : le corps de draw_hud est sauté
end

function draw_hud(label)
    print(8, 8, label)
end
```

[`examples/ch16-advanced/skip_hook_demo.lua`](examples/ch16-advanced/skip_hook_demo.lua)
est le programme complet. Les deux options peuvent aussi être données sur la
ligne de commande (`v32lua --help` les présente comme équivalentes aux
indications).

Usages typiques : faire taire une fonctionnalité pendant qu'on profile le reste
d'une cartouche (`--skip-fn`), mesurer ce que coûte une fonction, ou remplacer
une fonction dans du code que vous ne voulez pas modifier par un point
d'accroche (*hook*) qui traite lui-même certains appels (`--hook-fn`). Comme
l'appel a toujours lieu, le coût est celui d'un appel et d'un retour, pas zéro.

## Interopérabilité C (V32FFI)

> [!NOTE]
> Au moment de la rédaction, la **FFI est spécifiée mais pas implémentée** : le
> compilateur dispose d'un chargeur pour les lignes de marqueur
> `;;FFI name, arity` d'une bibliothèque C liée, mais rien ne l'appelle, et le
> lecteur des lignes de disposition mémoire décrites ci-dessous n'est pas encore
> écrit. Considérez cette section comme un aperçu du projet, et lisez
> [`doc/V32FFI.md`](https://github.com/wedge1020/v32lua/blob/main/doc/V32FFI.md)
> pour le texte de référence et à jour.

**V32FFI** est le projet qui doit permettre d'appeler depuis Lua, sans
répartition dynamique, des fonctions C compilées par
[v32cc](https://github.com/wedge1020/v32cc) (le compilateur C Vircon32 utilisé
par cette famille de projets). Les idées :

* **Convention d'appel.** Les fonctions C sont exportées comme des étiquettes
  d'assembleur précédées d'un tiret bas (`select_texture` devient
  `_select_texture`). Les arguments sont empilés de droite à gauche, l'appelant
  nettoie la pile, et le résultat est dans `R0`. Un nom Lua pointé tel que
  `Graphics.draw_region` se résout en `_Graphics_draw_region`.
* **La conversion des arguments suit le type du paramètre C**, pas les bits
  d'étiquette : un `int` est converti avec `CFI` à l'aller et `CIF` au retour,
  un `float` passe inchangé (un nombre Lua est déjà un float32), un `bool` est
  un test d'étiquette, et un pointeur (une table ou une chaîne en RAM) est son
  adresse brute en RAM. Un argument final manquant est complété par 0, puisque C
  n'a pas de `nil`.
* **La mémoire.** C et Lua partagent une seule RAM, donc la disposition change
  avec la FFI : C garde le bas de la RAM (le mot 0 est le pointeur nul de C, les
  globales C commencent au mot 1), le tas C vit dans une réserve, et **tous les
  mots de v32lua, `HEAP_POINTER` compris, passent au-dessus de la réserve**
  (« base Lua »). v32cc écrit la taille de sa partie dans le `.asm` lié
  (`;;FFI_MAX_MEM`, `;;FFI_C_HEAP`) et v32lua la lit à la compilation.
* **Valeurs conservées d'un appel à l'autre.** Une table, une chaîne ou une
  fermeture Lua passée à C est *empruntée* pour la durée de l'appel. C ne peut
  la conserver ensuite que si elle a été créée *en dehors* de toute arène
  ouverte, car `arena.release` la libérerait sous les pieds de C. Avec
  `--gc-check`, un appel à une fonction C déclarée comme conservant son argument
  le vérifie. C ne libère ni n'alloue jamais dans le tas Lua, et un manque de
  mémoire dans C affiche le même écran rouge.

Les marques d'arène sont de simples nombres et ne franchissent pas la frontière.

## Conseils de performance

Ces conseils s'appuient sur le code que le compilateur génère aujourd'hui (au
moment de la rédaction), pas sur des légendes. Mesurez avec `system.cycles()` ;
le budget est de **250 000 cycles par trame** (voir les
[notes sur le matériel](../asmref.fr.md#pièges-et-détails-matériels)).

**Appelez directement les fonctions globales nommées.** Un appel à une fonction
globale que le compilateur connaît par son nom devient un `CALL __function_NAME`
direct, avec les arguments empilés. Ne sont *pas* directs :

* une fonction rangée dans une table (`obj.update()`, `Module.f()`, `obj:m()`),
  qui fait une recherche dans la table puis passe par `__builtin_exec`, qui
  valide l'étiquette de la valeur et saute (une fermeture empile en plus ses
  upvalues) ;
* une fonction contenue dans une variable (`local f = g; f()`), une fonction de
  rappel ;
* une fermeture.

Pour du code exécuté des milliers de fois par trame, préférez une fonction
simple (`update_ball()`) à une méthode ou à un champ de table, et sortez
`local update = World.update` de la boucle si vous devez passer par la table.

**Les toutes petites fonctions sont intégrées en ligne.** Une fonction dont le
corps est un unique `return <expression>` d'au plus 16 nœuds d'AST (pas de
boucle, pas de récursion sur elle-même) est développée au point d'appel quand
chaque argument est une expression simple (un littéral, un nom de variable, ou
une arithmétique simple). Dans
[`perf_demo.lua`](examples/ch16-advanced/perf_demo.lua), `sq(a) + sq(b)` à
l'intérieur de `dist2` se compile sans aucun appel à `sq`, tandis que
`--no-inline` fait revenir les deux appels ; `dist2`, qui n'est pas minuscule,
est un `CALL` direct. Écrivez donc librement de petits utilitaires
(`function sq(x) return x*x end`) ; ils ne coûtent rien.

**Locales et globales.** Une locale est un emplacement de pile (`[BP - n]`) et
une globale un mot fixe (`[var_name]`) ; chacune représente un chargement ou un
rangement, donc aucune n'est « lente ». Préférez les locales dans les boucles,
car elles tiennent les valeurs hors de l'état global, raccourcissent les durées
de vie, et c'est elles que `v32opt -O2` peut promouvoir en registres et que
décrivent les indications de boucle (`;@loop`). Il y a 14 registres utilisables
(`R0` à `R13`) ; les expressions qui en demandent davantage débordent sur la
pile.

**L'accès aux ports est gratuit.** `ioports.gpu.x = v`, `ioports.inp.left`,
`ioports.tim.frames` et les autres se compilent en un seul `OUT` ou `IN`
(plus une conversion flottant/entier quand le port est entier). Pas de table,
pas d'appel. Un littéral affecté à un port entier est converti à la compilation.
Le compilateur reconnaît les ports à leur chemin écrit en entier : en créer un
alias (`local g = ioports.gpu; g.x = 5`) compile, mais sous forme de recherches
de table ordinaires, et non d'écritures sur un port (j'ai vérifié le code
généré) ; écrivez donc toujours les ports en entier.

**Les nombres coûtent peu, tout le reste coûte.** L'arithmétique est
l'instruction flottante du CPU précédée d'un test en ligne « est-ce un
nombre ? » ; l'appel à `__arith_coerce` qui suit est le chemin lent pour une
chaîne numérique. Gardez des opérandes numériques. Pour l'état, comparez des
nombres, pas des chaînes. Le `==` sur les chaînes compare leur *contenu*.

**Les tables.** `t[i]` avec une clé entière dans la partie tableau est lu en
ligne. Une lecture de champ `t.name` sonde le bloc de hachage en ligne en cas de
succès. Un `for` numérique évalue sa limite une seule fois, donc
`for i = 1, #t` ne pose pas de problème, mais `while i <= #t` appelle la routine
de longueur à chaque itération. Une table qui a une métatable passe toujours par
la routine de recherche générale pour une clé absente (c'est exactement ce
qu'est la recherche de méthode). Pré-dimensionnez et réutilisez les tables
([chapitre 13](13-memory-and-arenas.fr.md)).

**L'allocation est le principal coût caché.** Chaque `..`, `tostring`,
constructeur `{...}`, fermeture et méthode de chaîne alloue, consomme le temps de
l'allocateur, et par défaut ne rend jamais la mémoire (une arène ou le
[ramasse-miettes](13-memory-and-arenas.fr.md#choisir-un-mode-de-tas) le font). Le
remède est le même que pour la mémoire : allouez dans `init()`, réutilisez, et
donnez le nombre à `print` au lieu de construire une chaîne.

**Dessinez moins.** Le GPU peut dessiner 2 073 600 pixels par trame (9 écrans) ;
chaque dessin coûte la largeur x la hauteur de la région, plus 15 % avec un
zoom et 25 % avec une rotation, un effacement de l'écran coûte un demi-écran, et
au-delà du budget tout est silencieusement abandonné pour cette trame.
`ioports.gpu.pixels` indique ce qui reste. `spr()` vérifie son échelle et son
angle à chaque appel et choisit le moins coûteux des quatre dessins du GPU, donc
ne passez pas d'échelle ni d'angle dont vous n'avez pas besoin. `rectfill` est
un seul dessin. Un sprite d'arrière-plan plein écran à chaque trame consomme un
écran entier du budget ; utilisez `clear` (un demi-écran) ou un sprite plus
petit.

**Les opérations bit à bit** sur des entiers inférieurs à 2^24 (décalages de 0
à 7 pour `<<`, de 0 à 31 pour `>>`) sont calculées en ligne ; les opérandes plus
grands ou négatifs passent par un appel plus lent à l'environnement d'exécution.

**Laissez `v32opt` faire le reste.** `-L lua -O2` ou `-O3` apporte souvent un
gain sensible sans toucher à la source ([plus haut](#loptimiseur-v32opt)).

## Le NaN-boxing, avec un peu de détail

Chaque valeur Lua dans v32lua occupe exactement **un mot de 32 bits**. C'est
possible grâce au fonctionnement des flottants simple précision IEEE 754 : un
flottant dont les 8 bits d'exposant valent tous 1 (`0x7F800000`) est un infini
ou un NaN, et les bits restants d'un NaN sont libres. v32lua ne produit jamais
d'infini ni de NaN par l'arithmétique (voir plus bas), donc ces motifs binaires
sont libres de porter **d'autres types**.

* Un **nombre** est simplement un float32 : `FADD`, `FMUL`, etc. agissent
  directement dessus, sans décapsulage.
* Tout le reste a tous ses bits d'exposant à 1 ; le **bit 31** indique si la
  charge utile est une adresse en RAM ou en ROM, le **bit 22** s'il s'agit d'une
  chaîne ou d'une table/fonction, et les **22 bits** de poids faible forment la
  charge utile.

| Type | Étiquette (`word & 0xFFC00000`) | Charge utile |
| --- | --- | --- |
| nombre | tout ce qui n'est pas l'une des valeurs ci-dessous | le flottant lui-même |
| chaîne en ROM (un littéral) | `0x7FC00000` | décalage de la chaîne en ROM |
| fonction | `0x7F800000` | décalage du code en ROM ; avec le bit 21 (`0x00200000`) à 1, une fermeture : l'adresse en RAM / 2 de son enregistrement |
| table | `0xFF800000` | adresse en RAM de l'en-tête de la table |
| chaîne en RAM (construite à l'exécution) | `0xFFC00000` | adresse en RAM (4 ou plus) |
| `nil` | `0xFFC00000` | 0 |
| `false` | `0xFFC00000` | 1 |
| `true` | `0xFFC00000` | 2 |
| (pierre tombale, réservé) | `0xFFC00000` | 3 |

Les chaînes en RAM partagent une étiquette avec `nil`/`false`/`true` ; une
charge utile inférieure à 4 est une constante, 4 et au-delà une vraie adresse de
chaîne (l'allocateur ne distribue jamais d'adresse inférieure à 4).

Ce tableau vaut pour le mode flottant. En [mode entier](#mode-entier---int), un
nombre est l'entier lui-même et les étiquettes passent à `0x7F000000`
(fonction), `0x7F400000` (chaîne en ROM), `0x7F800000` (table) et `0x7FC00000`
(chaîne en RAM, `nil`, `false`, `true`), avec les mêmes charges utiles.

Ce que cela vous apporte :

* **Une valeur est un mot.** Elle se déplace en un seul `MOV` vers un registre,
  un emplacement de pile, une entrée de table ou une globale, et un emplacement
  de table occupe un mot.
* **Les tests de type se résument à un masque et une comparaison.** `type()`,
  `#`, `tostring()` et l'indexation de table aiguillent sur
  `word & 0xFFC00000`. L'égalité est le plus souvent une comparaison de motifs
  binaires ; seules les chaînes demandent davantage (elles se comparent par leur
  contenu).
* **La véracité** ne se teste que contre `nil` et `false` : `0` et `""` sont
  vrais, comme en Lua.

Ce qui en découle (les limites) :

* **Des charges utiles de 22 bits.** La RAM fait exactement 4M mots, donc toute
  adresse en RAM tient. Une adresse en ROM est stockée sous forme de décalage et
  le bit de page est rajouté à l'usage, ce qui restreint **l'emplacement des
  données en ROM** : les chaînes en ROM et le code des fonctions doivent se
  trouver dans les 4M premiers mots (16 Mo) de la ROM du programme, et comme une
  fermeture est une étiquette de fonction avec le bit 21 à 1, *le code des
  fonctions simples doit se trouver dans les 2M premiers mots* (8 Mo). Les
  textures et les sons ne comptent pas. Le vecteur d'entrée vérifie les deux
  limites au démarrage et affiche `CART ERROR: PROGRAM CODE EXCEEDS 2M ROM WORDS`
  ou `... DATA EXCEEDS 4M ROM WORDS` au lieu de se comporter de travers. Les
  vraies cartouches en sont très loin. Les cartes de tuiles comptent : une carte
  de tuiles est une donnée de la ROM du programme, un mot par case.
* **Les nombres sont des float32.** 24 bits significatifs : les entiers sont
  exacts jusqu'à 2^24 = 16 777 216, et il n'y a pas de type entier distinct
  (`--int` échange le float32 contre des entiers de 32 bits dans tout le
  programme). Les compteurs de trames, les scores et les mots de carte mémoire
  au-delà perdent en précision, et `0xDEADBEEF` est arrondi.
* **Des mots bruts qui ressemblent à des valeurs.** Les couleurs compactées
  renvoyées par `rgba()`, `color()` et `hex()` sont des mots bruts de 32 bits,
  pas des nombres Lua, et une couleur dont les bits de poids fort valent par
  hasard `0xFFC00000` *est* `nil` pour le reste du programme. Gardez les
  couleurs sous forme de composantes et appelez `rgba()` là où vous dessinez.
* **Ni infini ni NaN.** Une opération arithmétique qui en produirait un renvoie
  à la place une valeur finie, car elle se relirait comme une valeur étiquetée :
  `x / 0` vaut plus ou moins `math.huge`, `x % 0` vaut 0, `math.log(0)` vaut
  moins `math.huge`, `math.sqrt(-4)` vaut 0, `math.acos` borne son argument. (Le
  matériel lui-même lève une erreur CPU pour certains de ces cas.)
* **Les chaînes occupent un mot par caractère**, plus un zéro terminal. Elles
  coûtent 4 octets par caractère ; une chaîne de 100 caractères fait 101 mots.
* **Les listes à valeurs multiples sont plafonnées à 32 valeurs** (retours,
  `...`, `unpack`) ; les valeurs en trop sont abandonnées.

Le raisonnement complet au niveau des bits (et les alternatives envisagées pour
les limites de ROM, comme des réserves de chaînes proches/lointaines et des
trampolines) se trouve dans
[`doc/NaN_boxing.md`](https://github.com/wedge1020/v32lua/blob/main/doc/NaN_boxing.md)
et
[`doc/FEATURES.md`](https://github.com/wedge1020/v32lua/blob/main/doc/FEATURES.md).

## Limites et feuille de route

D'après le README du projet (« Roadmap / Not Yet Implemented »), au moment de
la rédaction. Ce sont des manques connus et délibérés, pas des bogues :

* **Erreurs et appels protégés :** pas de `pcall`, `error` ni `assert`.
* **Chaînes :** pas de `string.match` ni de `gmatch` ; `string.format` ne peut
  pas s'utiliser comme méthode (`("%d"):format(x)` est une erreur de
  compilation : utilisez `string.format(...)`).
* **Métatables :** `__index`, `__newindex`, `__call`, `__tostring`,
  `__len`, `__metatable` fonctionnent ; les événements d'arithmétique, de
  comparaison et de concaténation (`__add`, `__eq`, `__lt`, `__concat`,
  `__unm`, ...) ne fonctionnent pas.
* **Fonctions :** pas de `select()`, et `next()` ne peut pas être appelée comme
  une fonction (`pairs()` fonctionne). Pas de coroutines. Les listes à valeurs
  multiples sont plafonnées à 32 valeurs.
* **Les opérateurs bit à bit** agissent sur les mots de 32 bits des nombres
  float32 : un résultat de plus de 24 bits significatifs est arrondi, `x << 32`
  et au-delà diffèrent des entiers 64 bits de Lua, et `>>` d'un nombre négatif
  diffère.
* **Le ramasse-miettes** est optionnel. Le tas par défaut est un allocateur
  linéaire (*bump allocator*) qui ne recycle que les blocs devenus trop petits
  pour une table qui grandit ; `--gc arena` et `--gc
  marksweep` en libèrent davantage ([chapitre 13](13-memory-and-arenas.fr.md)). Le
  ramasse-miettes arrête le programme pendant qu'il travaille (il n'y a pas de
  mode incrémental), et il n'y a ni tables faibles ni finaliseurs `__gc`.
* **L'interopérabilité C** est spécifiée, pas implémentée (voir plus haut).
* **Un diagnostic de portée** manque encore : une `local` déclarée dans un bloc
  hors de toute fonction au niveau du chunk (un `do ... end` nu, ou le corps d'un
  `if`/`while`/`for` en tête de fichier) peut être lue plus tard par une
  fonction sans que le compilateur le vérifie. Gardez les locales de premier
  niveau au premier niveau.
* **Les couches de compatibilité.** PICO-8 et TIC-80 ont chacun leurs propres
  manques (PICO-8 : `pal`/`palt` ne font rien et émettent un avertissement, pas
  de `clip`, de `pget` ni de chargement multi-cartouche ; TIC-80 : `tri`,
  `elli`, `clip`, `font`, et écrire l'écran, la palette ou les registres de son
  via `poke` n'a aucun effet visible). Ils sont listés dans les chapitres sur
  l'API et dans
  [`doc/PICO8.md`](https://github.com/wedge1020/v32lua/blob/main/doc/PICO8.md)
  et
  [`doc/TIC80.md`](https://github.com/wedge1020/v32lua/blob/main/doc/TIC80.md).
* **Le clavier et la souris** n'existent qu'avec un adaptateur matériel v32io ou
  l'émulateur modifié ([chapitre 8](08-input.fr.md)).

Ce qui n'est *pas* une limite de v32lua mais de la console : 4M mots de RAM,
250 000 cycles et environ 2 millions de pixels GPU par trame, et une carte
mémoire de 256k mots.

Pour la liste complète et à jour, lisez la section feuille de route du README et
le `CHANGELOG.md` de la version que vous utilisez, tous deux dans le
[dépôt de v32lua](https://github.com/wedge1020/v32lua).

C'est la fin du guide. Les chapitres de référence sont la prochaine étape quand
il vous faut une signature exacte : la
[référence de l'API native](api/native-api.fr.md).

---

← [15. Bibliothèques et structure de projet](15-libraries-and-structure.fr.md) · [Index](README.fr.md) · [A. API native](api/native-api.fr.md) →
