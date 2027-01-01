[English](16-language-aids-and-traces.md) | [Español](16-language-aids-and-traces.es.md) | **Français**

# 16. Aides au langage et traces

Jusqu'ici, v32sim a montré des mots : registres, RAM, ports. Le chapitre 7 a ajouté les lignes de source et les variables C. Ce chapitre couvre le reste de ce que v32sim sait du langage dans lequel une cartouche a été écrite, ainsi que des manières d'enregistrer une exécution pour l'étudier ensuite.

- **Lua.** Un programme v32lua garde ses valeurs dans un format compact, et ses chaînes et ses tables dans un tas qui ne fait que croître, sauf si le programme en décide autrement. `-L lua` affiche les valeurs comme des valeurs Lua, `--heap` suit le tas trame par trame, et un point de surveillance sur le pointeur du tas trouve la ligne qui alloue.
- **Symboles C.** Le fichier de symboles de v32cc, et que faire quand il n'est pas à côté de la cartouche.
- **Traces du GPU et du SPU.** Tout ce qu'un programme écrit vers les puces vidéo et son, trame par trame, dans un fichier qui peut être relu sous forme de texte.
- **Son.** Ce que joue le programme, mixé dans un fichier WAV.
- **V32TRACE.** L'enregistreur pour les cartouches produites par un traducteur (GBtoV32, NEStoV32, ...) : où un programme traduit s'est arrêté sur une erreur, ce qu'il faisait, et comment le rejouer.

Les programmes :

- `hud` et `hud_arena`, dans [`examples/hud/`](examples/hud/) : deux versions d'un affichage de score en Lua, compilées avec `make` dans ce dossier.
- Pong, de la série v32as (`v32as/examples/pong`, compilé comme au chapitre 12), pour les traces. Les scripts sont dans [`examples/traces/`](examples/traces/).
- `gap`, dans [`examples/v32trace/`](examples/v32trace/) : un petit programme en assembleur qui se comporte comme une cartouche traduite.
- `visits`, du chapitre 15, pour les symboles C.

> [!IMPORTANT]
> Les sessions Lua demandent **v32lua `20261204-dev`** ou une version ultérieure. Les versions plus anciennes marquent le code de l'allocateur du tas avec la dernière ligne de votre programme, si bien qu'une pile d'appels relevée à l'intérieur nomme la mauvaise ligne (voir [Qui l'a alloué ?](#qui-la-alloué-)).

## Sommaire

- [Le programme Lua](#le-programme-lua)
- [Valeurs Lua : -L lua](#valeurs-lua---l-lua)
- [Le tas : --heap](#le-tas----heap)
- [Qui l'a alloué ?](#qui-la-alloué-)
- [Une arène](#une-arène)
- [Symboles C](#symboles-c)
- [Traces du GPU et du SPU](#traces-du-gpu-et-du-spu)
- [Le son dans un fichier WAV : --audio](#le-son-dans-un-fichier-wav----audio)
- [V32TRACE : cartouches issues d'un traducteur](#v32trace--cartouches-issues-dun-traducteur)
- [Résumé](#résumé)

## Le programme Lua

[`hud.lua`](examples/hud/hud.lua) est la ligne de score d'un jeu, et rien d'autre :

```lua
--#title "HUD"
-- v32sim chapitre 16 : une ligne de score, reconstruite à chaque trame
score = 0
best  = { name = "ACE", points = 120 }

function game_loop()
    score = score + 1
    local text = "SCORE " .. score
    ioports.gpu.clear("black")
    print(8, 8, text)
    print(8, 32, "BEST " .. best.name)
end
```

Il a un nombre global, une table globale, une chaîne locale et deux concaténations de chaînes par trame. Le [`Makefile`](examples/hud/Makefile) le compile avec les informations de débogage :

```sh
$ cd v32sim/examples/hud
$ make
v32lua -g --no-build-scripts -o obj/hud.asm hud.lua
v32as -g obj/hud.asm -o obj/hud.vbin
packrom obj/hud.xml -o bin/hud.v32
...
```

## Valeurs Lua : -L lua

v32lua stocke chaque valeur Lua dans un seul mot de 32 bits. Un nombre est un simple flottant. Toute autre sorte de valeur utilise un motif de **NaN** flottant qu'aucun calcul ne produit : les bits de poids fort disent de quelle sorte il s'agit, et les bits de poids faible contiennent une adresse. Deux de ces motifs apparaissent dans ce chapitre :

| Mot | Valeur Lua |
|---|---|
| un flottant | un nombre |
| `0xFF8xxxxx` | une table à l'adresse RAM `xxxxx` |
| `0xFFCxxxxx` | une chaîne à l'adresse RAM `xxxxx` |

Lues comme des mots bruts, ces valeurs n'ont guère de sens. Avec `-L lua` (le mode source du chapitre 7, pour Lua), v32sim les décode. [`sessions/values.cmd`](examples/hud/sessions/values.cmd) s'arrête à la ligne 10 lors de la deuxième trame et regarde autour :

```text
$ v32sim -q --fast -L lua bin/hud.v32 < sessions/values.cmd
[break] 0x2000005A (hud.lua:10 in game_loop)
[breakpoint] triggered on 0x2000005A (hud.lua:10 in game_loop)
[breakpoint] triggered on 0x2000005A (hud.lua:10 in game_loop)
score = 2.0000    (lua, @0x0000007B, global)
best = table: 0x000095 {["name"] = "ACE", ["points"] = 120.0000}    (lua, @0x0000007C, global)
text = "SCORE 2"    (lua, BP-1)
text(0x003FFFED)/s: "SCORE 2"
text(0x003FFFED): 0xFFC000ED
best(0x0000007C)/x: 0xff800095
```

- `locals` liste les variables globales du programme et les variables locales de la fonction courante. Chaque valeur est affichée à la manière de Lua : le nombre comme un nombre, la table avec son contenu, la chaîne entre guillemets. À la fin de chaque ligne figure l'endroit où vit la valeur : une globale dans un mot fixe de la RAM, une locale sur la pile (`BP-1`).
- `print/s text` suit la chaîne.
- `print text` montre le mot lui-même : `0xFFC000ED`, une chaîne à l'adresse `0xED`.
- `x/x best` montre `0xff800095`, une table à `0x95`.

Les deux adresses sont dans le bas de la RAM, là où se trouve le tas de v32lua. Ce tas est le sujet de la section suivante.

> [!NOTE]
> Les nombres Lua sont des flottants, donc `score` vaut `2.0000`, et non `2`. Le programme a affiché `SCORE 2` parce que le `tostring` de v32lua écrit un nombre entier sans décimales.

## Le tas : --heap

Chaque `..` de `hud.lua` crée une nouvelle chaîne, et une nouvelle chaîne prend de la place sur le tas. Par défaut, le tas de v32lua est un **allocateur à incrément** (*bump allocator*) : un pointeur, gardé dans le mot 0 de la RAM, qui monte chaque fois que quelque chose est alloué et ne redescend jamais. C'est la façon la plus rapide d'allouer, et elle convient à un programme qui construit ses chaînes une fois au démarrage. Un programme qui construit une nouvelle chaîne à chaque trame utilise un peu plus de mémoire à chaque trame.

`--heap` affiche l'état du tas à la fin de chaque trame :

```text
$ v32sim -r -q --fast --max-frames=600 --heap bin/hud.v32 < /dev/null
HEAP F2 ptr=0x000000ED used=88 peak=88 free=0 blocks=0
HEAP F3 ptr=0x000000FE used=105 peak=105 free=0 blocks=0
HEAP F4 ptr=0x0000010F used=122 peak=122 free=0 blocks=0
...
HEAP F600 ptr=0x00002CE5 used=11344 peak=11344 free=0 blocks=0
HEAP PEAK used=11344 ptr=0x00002CE5 frame=600
HEAP END ptr=0x00002CE5 used=11344 peak=11344 free=0 blocks=0 frame=600
```

`ptr` est le pointeur du tas, `used` les mots utilisés, `peak` le maximum jamais utilisé ; `free` et `blocks` comptent l'espace qui a été rendu. Ici, 17 mots de plus sont utilisés à chaque trame (88, 105, 122, ...), et rien n'est rendu. Cela fait 11 344 mots après dix secondes et environ 3,7 millions après une heure, soit presque toute la RAM. Le jeu manquerait de mémoire après un peu plus d'une heure.

La ligne commence par le numéro de trame, si bien que `grep` et `awk` peuvent suivre un nombre donné. `--heap` lit les noms des variables du tas dans les lignes `%define` du `.asm` du programme, qu'il trouve là où il trouve les fichiers de débogage (à côté de la cartouche, ou dans `obj/` comme ici) ; donnez `--heap=PROG.asm` quand il est ailleurs.

## Qui l'a alloué ?

Avec une seule chaîne par trame, il est facile de deviner où va la mémoire. Dans un vrai jeu, ce ne l'est pas, et l'endroit où regarder est celui où le pointeur du tas bouge. Un point de surveillance sur le mot 0 de la RAM y arrête le programme. Deux détails du chapitre 5 comptent ici :

- `watch 0x0` surveillerait un port d'E/S, et non la RAM, à cause de la règle des trois chiffres.
- Un point de surveillance simple s'arrêterait à chaque allocation.

La session donne donc un nom au mot, et surveille son passage au-delà d'une valeur. [`sessions/leak.cmd`](examples/hud/sessions/leak.cmd) :

```text
$ v32sim -q --fast bin/hud.v32 < sessions/leak.cmd
Watchpoint set: [0x00000000] > 0x00000200 (grown)
[wpoint] triggered: grown [0x00000000] > 0x00000200 (current: 0x00000205 vs 0x00000200)
#0  ?? [0x2000015E]
#1  ?? [0x2000133D]
#2  game_loop (hud.lua:11)  [0x200000B4]
#3  ?? [0x20000020]
#4  __boot (StubBios.asm:71)  [0x10000008]
#2  game_loop (hud.lua:11)  [0x200000B4]
11	    print(8, 32, "BEST " .. best.name)
      7	    score = score + 1
      8	    local text = "SCORE " .. score
      9	    ioports.gpu.clear("black")
     10	    print(8, 8, text)
=>   11	    print(8, 32, "BEST " .. best.name)
     12	end
```

Les commandes étaient `label 0x00000000 heap_top`, `watch heap_top > 0x00000200 grown`, `continue`, `bt`, `frame 2` et `list`.

Le pointeur a dépassé `0x200` au milieu d'une allocation. La pile d'appels a deux niveaux sans nom en haut, puis la ligne Lua qui a demandé la mémoire : la ligne 11, `"BEST " .. best.name`. Le nom du meilleur joueur ne change jamais, et pourtant cette ligne reconstruit la même chaîne à chaque trame. La ligne 8 fait de même avec le score. L'une ou l'autre ligne aurait pu être celle qui a franchi `0x200` ; relancez la session avec une autre limite et elle peut s'arrêter sur l'autre.

Les deux niveaux marqués `??` appartiennent à la bibliothèque d'exécution de v32lua, qui a des étiquettes mais pas de lignes de source. Pour les nommer, cherchez les adresses dans le fichier de symboles placé à côté des fichiers de débogage :

```sh
$ grep -E '^F,__(malloc_bump|strcat_alloc),' obj/hud.vbin.sym
F,__malloc_bump,0x2000014F,17,,
F,__strcat_alloc,0x20001336,11,,
```

`0x2000015E` est dans `__malloc_bump` (17 mots à partir de `0x2000014F`) et `0x2000133D` dans `__strcat_alloc` : la concaténation a demandé de la place à l'allocateur.

> [!NOTE]
> Les versions de v32lua antérieures à `20261204-dev` marquaient les instructions de l'allocateur avec la dernière ligne du programme (ici `hud.lua:12`), si bien que le niveau `#0` affichait `game_loop (hud.lua:12)` et que `bt` semblait contenir deux fois la même fonction. Le correctif a été trouvé pendant la rédaction de ce chapitre. Si vous voyez cela, mettez v32lua à jour.

## Une arène

v32lua offre plus d'une issue. `--#gc arena` active les **arènes** : `arena.mark()` enregistre le pointeur du tas, et `arena.release(m)` le ramène en arrière, libérant tout ce qui a été alloué depuis. [`hud_arena.lua`](examples/hud/hud_arena.lua) place le travail de chaque trame entre les deux :

```lua
--#gc arena
...
function game_loop()
    local m = arena.mark()
    score = score + 1
    local text = "SCORE " .. score
    ioports.gpu.clear("black")
    print(8, 8, text)
    print(8, 32, "BEST " .. best.name)
    arena.release(m)
end
```

```text
$ v32sim -r -q --fast --max-frames=600 --heap bin/hud_arena.v32 < /dev/null
HEAP F2 ptr=0x0000011F used=119 peak=136 free=0 blocks=0 floor=0x00000000 pin=0x00000000 depth=0 stack=-
HEAP F3 ptr=0x0000011F used=119 peak=136 free=0 blocks=0 floor=0x00000000 pin=0x00000000 depth=0 stack=-
...
HEAP F600 ptr=0x0000011F used=119 peak=138 free=0 blocks=0 floor=0x00000000 pin=0x00000000 depth=0 stack=-
HEAP PEAK used=138 ptr=0x00000132 frame=101
HEAP END ptr=0x0000011F used=119 peak=138 free=0 blocks=0 frame=600 floor=0x00000000 pin=0x00000000 depth=0 stack=-
```

`used` est le même à la fin de chaque trame, parce que chaque trame rend ce qu'elle a pris. `peak` est ce dont une trame a besoin au plus fort de son activité. Il augmente de un mot deux fois : à la trame 11, quand le score atteint 10, et à la trame 101, quand il atteint 100, parce que la chaîne s'allonge à chaque fois d'un caractère. `HEAP PEAK` nomme la trame où cela s'est produit. La version à arène affiche aussi l'état propre de l'arène : `floor` et `pin` (le point le plus bas auquel une libération peut revenir) et `depth` (combien de marques sont ouvertes). Un `depth` qui ne cesse de croître signale un `mark` sans son `release`.

Une autre issue consiste à ne pas construire la chaîne à chaque trame : créez `"BEST " .. best.name` une seule fois, hors de `game_loop`, et ne construisez le texte du score que lorsque le score change. `--heap` vous dit si un changement de ce genre a fonctionné.

La troisième est le ramasse-miettes de v32lua, `--#gc marksweep` (v32lua `20261213-dev` et ultérieur). `--heap` fonctionne là aussi, mais suivez `used - free` : un passage du ramasse-miettes transforme les blocs morts en blocs libres, et `used` reste souvent là où il était. La [série v32lua](../v32lua/13-memory-and-arenas.fr.md#mesurer-le-tas) montre les lignes autour d'un passage du ramasse-miettes.

## Symboles C

Un programme C compilé avec `v32cc -g` a un fichier de débogage de plus, `NAME.asm.sym`, avec ses variables globales et ses fonctions (le chapitre 4 et le chapitre 7 l'ont utilisé). v32sim le lit, ainsi que les autres fichiers de débogage, à côté de la cartouche et dans le dossier `obj/` voisin, la disposition qu'utilisent les Makefiles de la série. Quand la cartouche est ailleurs, les noms disparaissent :

```text
$ cp bin/visits.v32 /tmp/alone/ && cd /tmp/alone
$ printf 'run 5\nprint visits\nbt\nquit\n' | v32sim -q --fast visits.v32
[ERROR] unknown symbol 'visits' (a label of the debug files, or a C global from NAME.asm.sym; 'label 0xADDR NAME' defines one by hand)
#0  0x2000038A
#1  0x20000FA2
#2  0x20001694
```

Deux options les font revenir :

- **`--symbol-file=FILE`** lit les symboles de données d'un fichier `.asm.sym` supplémentaire. Les globales reviennent ; les tables de lignes, non, donc `bt` affiche toujours des adresses brutes.
- **`--debug-dir=DIR`** ajoute un dossier où chercher tous les fichiers de débogage, si bien que tout revient :

```text
$ printf 'run 5\nprint visits\nbt\nquit\n' | v32sim -q --fast --debug-dir=$HOME/v32ref/v32sim/examples/visits/obj visits.v32
visits(0x00000004): 0xFFFFFFFF
#0  end_frame (time.h:177)
#1  storage_wait_ready (storage.h:395)  [0x20000FC7]
#2  main (visits.c:62)  [0x200016B3]
#3  ?? [0x20000004]
#4  __boot (StubBios.asm:71)  [0x10000008]
```

(`visits` vaut -1 parce qu'il n'y avait pas de carte : chapitre 15.) `--symbol-file` sert dans le cas où vous n'avez que le fichier de symboles, par exemple d'une compilation dont les autres fichiers de débogage n'ont pas été conservés.

## Traces du GPU et du SPU

`--gpu-trace=FILE` enregistre chaque valeur que le programme écrit sur un port du GPU, et `--spu-trace=FILE` fait de même pour le SPU, avec une marque à la fin de chaque trame. Les fichiers sont binaires et compacts ; `--trace-dump=FILE` en affiche un sous forme de texte, et n'a besoin d'aucune cartouche. Le format est décrit dans le [TRACE-FORMAT](https://github.com/wedge1020/v32sim/blob/main/docs/TRACE-FORMAT.md) de v32sim.

[`examples/traces/record.sh`](examples/traces/record.sh) enregistre 400 trames de Pong, avec START appuyé à la trame 10 :

```sh
$ cd v32sim/examples/traces
$ ./record.sh
$ ls -l out
-rw-r--r-- 1 user user 1316591 Dec  4 06:45 pong.gtr
-rw-r--r-- 1 user user    2290 Dec  4 06:45 pong.str
```

La commande qu'il contient est :

```sh
v32sim -r -q --fast --max-frames=400 --input='START@10' \
    --gpu-trace=out/pong.gtr --spu-trace=out/pong.str ../../../v32as/examples/pong/bin/pong.v32
```

Le vidage de la trace du SPU commence par les sons que contient la cartouche, puis viennent les écritures :

```text
$ v32sim --trace-dump=out/pong.str | grep -v '^F '
V32TRACE version 1 spu
N 3
S id=-1 length=105728 loop=0 start=0 end=105727
S id=0 length=3087 loop=0 start=0 end=3086
S id=1 length=2205 loop=0 start=0 end=2204
S id=2 length=19845 loop=0 start=0 end=19844
W 0x303 SPU_SelectedChannel = 0x00000000 (0)
W 0x309 SPU_ChannelAssignedSound = 0xFFFFFFFF (-1)
W 0x303 SPU_SelectedChannel = 0x00000001 (1)
W 0x300 SPU_Command = 0x00000032 (50)
W 0x309 SPU_ChannelAssignedSound = 0x00000002 (2)
W 0x302 SPU_SelectedSound = 0x00000002 (2)
W 0x305 SPU_SoundPlayWithLoop = 0x00000000 (0)
W 0x30A SPU_ChannelVolume = 0x3F800000 (1065353216)
W 0x30B SPU_ChannelSpeed = 0x3F800000 (1065353216)
W 0x300 SPU_Command = 0x00000030 (48)
...
E 400
```

Les types d'enregistrements :

| Enregistrement | Signification |
|---|---|
| `N` | le nombre de sons (SPU) ou de textures (GPU) de la cartouche |
| `S` | un son : son numéro (-1 est celui du BIOS) et sa longueur en échantillons |
| `T` | une texture et sa taille (trace du GPU) |
| `W` | une écriture sur un port : le port, son nom, la valeur |
| `F` | la fin d'une trame ; les écritures qui la précèdent appartiennent à cette trame |
| `E` | la fin de l'exécution |

Le `grep -v` a retiré les 400 lignes `F`, donc dans ce listing les numéros de trame sont perdus. Chaque lecture d'un son est le même groupe d'écritures : sélectionner un canal, l'arrêter (commande 50), assigner un son, régler la boucle, le volume et la vitesse, jouer (commande 48). C'est la routine `_sfx_play` de Pong, qui utilise les canaux 1 à 15 à tour de rôle.

Un vidage est du texte, donc un petit script `awk` peut répondre à une question à son sujet. [`plays.awk`](examples/traces/plays.awk) affiche chaque son joué, avec sa trame et son canal :

```text
$ v32sim --trace-dump=out/pong.str | awk -f plays.awk
frame 137: channel 1 plays sound 2; 
frame 316: channel 2 plays sound 1; 
frame 323: channel 3 plays sound 2; 
```

Le son 2 est `SND_SCORE` et le son 1 `SND_WALL`, dans l'ordre des lignes `%sound` de `pong.asm` : personne n'a bougé de raquette, donc la balle en a dépassé une à la trame 137, a rebondi sur un mur à la 316 et est de nouveau passée à la 323. [`draws.awk`](examples/traces/draws.awk) fait de même pour la trace du GPU, en comptant les effacements et les dessins de chaque trame et en n'affichant que les trames où les comptes changent :

```text
$ v32sim --trace-dump=out/pong.gtr | awk -f draws.awk
frame 0: 1 clears, 0 draws
frame 1: 1 clears, 76 draws
frame 11: 1 clears, 20 draws
```

La trame 0 est celle du BIOS, qui efface l'écran. L'écran titre demande 76 dessins par trame, le jeu 20. La trame 11 est la première après START, maintenu à la trame 10. Les comptes viennent des écritures sur `GPU_Command` (16 est un effacement, 17 à 20 les quatre sortes de dessin).

Ce qui fait d'une trace plus qu'un journal, c'est qu'elle peut être **rejouée** sans le programme : la trace contient tout ce qu'on a dit au GPU et au SPU, si bien qu'un outil peut la fournir à la logique vidéo et son de la console elle-même et la chronométrer, ou comparer deux exécutions écriture par écriture. Cet outil, `v32gpureplay`, est l'un des outils oracles du chapitre 17. Les traces sont aussi ce qu'il faut joindre à un rapport de bogue concernant l'affichage ou le son, puisqu'elles contiennent le flux exact des commandes.

> [!TIP]
> La trace du GPU d'une exécution complète grossit d'environ 3 Ko par trame pour Pong, et de bien plus pour un jeu avec des centaines de dessins. N'enregistrez que les trames dont vous avez besoin : gardez `--max-frames` court, et utilisez `--input` pour arriver vite au passage intéressant.

## Le son dans un fichier WAV : --audio

La trace du SPU dit ce que le programme a demandé ; **`--audio=FILE`** (nécessite v32sim 20261224-dev ou plus récent) écrit ce que cela donne à l'oreille, mixé comme le fait la console, dans un fichier WAV : 44100 Hz, stéréo 16 bits, 735 échantillons par trame. La même exécution de Pong :

```text
$ v32sim -r -q --fast --max-frames=400 --input='START@10' --audio=out/pong.wav \
      ../../../v32as/examples/pong/bin/pong.v32 < /dev/null
$ ls -l out/pong.wav
-rw-r--r-- 1 user user 1178984 Dec 24 16:43 out/pong.wav
```

Cela fait 401 trames de son, environ 6,7 secondes, écrites aussi vite que tourne `--fast`. Les trois sons de la trace s'y trouvent, chacun une trame après celle que nomme la trace (137, 316, 323), car le fichier commence par une trame de silence. Écoutez-le avec n'importe quel lecteur audio, ou comparez deux fichiers avec `cmp` pour vérifier qu'une modification n'a pas touché au son.

## V32TRACE : cartouches issues d'un traducteur

Certaines cartouches Vircon32 n'ont pas du tout été écrites pour Vircon32. GBtoV32 et NEStoV32 **traduisent** des programmes Game Boy et NES en code Vircon32. Un traducteur travaille bloc par bloc. Chaque bloc du programme d'origine (« invité », *guest*) devient un bloc de code Vircon32, et le traducteur nomme ce bloc d'après l'adresse invitée dont il provient. Quand il rencontre quelque chose qu'il ne sait pas encore traduire, par exemple un opcode qu'il ne prend pas en charge ou du code que le jeu écrit en RAM, il insère un appel à une **routine de piège** (*trap routine*). Cette routine arrête la cartouche avec un message à l'écran.

Quand un joueur tombe sur un piège, l'auteur du traducteur a besoin de savoir de quelle adresse invitée il s'agissait, ce qui y a mené et comment le reproduire. **V32TRACE** est la manière convenue de l'enregistrer. La spécification, [V32TRACE-SPEC](https://github.com/wedge1020/v32sim/blob/main/docs/V32TRACE-SPEC.md), est partagée par les traducteurs, v32sim et un DesktopEmulator modifié. Le traducteur écrit deux fichiers à côté de la cartouche :

- **`<cart>.v32trace.meta`** dit quelles étiquettes sont des pièges, comment les étiquettes de blocs codent les adresses invitées et quels mots de la RAM lire quand un piège se déclenche.
- **`<cart>.labels.txt`** contient les étiquettes de la cartouche, une ligne `0xADDRESS name` par étiquette.

`v32sim --v32trace=PREFIX` les lit, exécute la cartouche et écrit trois fichiers : `PREFIX.traps.txt` (une ligne par piège distinct, pour les programmes), `PREFIX.blocks.txt` (chaque bloc invité qui s'est exécuté, pour la couverture) et `PREFIX.trace.txt` (un rapport pour les humains).

### Une cartouche traduite de substitution

[`gap.asm`](examples/v32trace/gap.asm) se comporte comme une cartouche traduite, écrite à la main. Son programme invité compte les trames dans le mot `0x100` de la RAM. La boucle principale est le bloc invité `0:0150`. Quand A est appuyé, il passe au bloc invité `0:0160`, qui contient un opcode que le « traducteur » n'a pas su traiter. Ce bloc stocke l'adresse invitée de l'opcode dans le mot `0x101` de la RAM et appelle la routine de piège :

```asm
_b0_0150:                           ; bloc invité 0:0150, la boucle principale
    mov   R0, [R6]
    iadd  R0, 1
    mov   [R6], R0
    in    R1, INP_GamepadButtonA
    igt   R1, 0
    jt    R1, _b0_0160
    wait
    jmp   _b0_0150

_b0_0160:                           ; bloc invité 0:0160 : opcode DD en 0:0163, pas de traduction
    mov   R0, 0x0163
    mov   [TRAP_PC], R0
    call  _trap_unknown_op
    jmp   _b0_0150

_trap_unknown_op:                   ; code d'exécution : une routine de piège
    wait
    jmp   _trap_unknown_op
```

Son [fichier meta](examples/v32trace/gap.v32trace.meta) :

```text
format 2
arch demo
trap _trap_unknown_op
block _b%x_%x
capture trappc 101 1
capture frames 100 1 volatile
resume
```

| Ligne | Signification |
|---|---|
| `trap _trap_unknown_op` | atteindre cette étiquette est un piège |
| `block _b%x_%x` | une étiquette comme `_b0_0160` commence le bloc invité de la banque 0, adresse `0160` (un motif `scanf`) |
| `capture trappc 101 1` | lors d'un piège, lire 1 mot à l'adresse RAM `0x101` et l'appeler `trappc` |
| `capture frames 100 1 volatile` | la même chose pour le compteur de trames ; `volatile` signifie que la valeur change d'un déclenchement à l'autre, si bien que deux déclenchements du même piège à des trames différentes comptent quand même comme un seul piège |
| `resume` | après un piège, redémarrer la cartouche |

Un vrai traducteur écrit aussi des lignes `words` et `fnv1a`, qui identifient la compilation. Si elles ne correspondent pas à la cartouche, v32sim ignore le fichier meta. Cela évite que les fichiers d'une ancienne compilation décrivent une nouvelle.

Le fichier d'étiquettes provient du fichier de symboles qu'écrit v32as, et les deux fichiers vont à côté de la cartouche. [`trace.sh`](examples/v32trace/trace.sh) fait tout cela et enregistre une session au cours de laquelle A est appuyé à la trame 100 :

```sh
v32as -g --build-scripts=sh -o obj/gap.vbin gap.asm
NO_OPT=1 bash ./Make.sh >/dev/null
awk -F, '/^F,/{printf "%s %s\n",$3,$2}' obj/gap.vbin.sym > bin/gap.labels.txt
cp gap.v32trace.meta bin/
mkdir -p out
v32sim -r -q --fast --max-frames=400 --input='A@100-102' --v32trace=out/gap bin/gap.v32 </dev/null
```

```text
$ ./trace.sh
[v32trace] TRAP #1 at cart frame 100: trap
[v32trace] 1 distinct trap/event, 1 restart -> out/gap.traps.txt, out/gap.blocks.txt, out/gap.trace.txt
```

(Si le fichier meta et les étiquettes ne peuvent pas se trouver à côté de la cartouche, `--v32trace-meta=FILE` et `--v32trace-labels=FILE` les désignent.)

### Les trois fichiers

Le fichier pour les programmes :

```text
$ cat out/gap.traps.txt
# V32TRACE-traps 2 cart=gap.v32 fnv1a=46175B60 restarts=1
TRAP n=1 cartframe=100 count=1 arch=demo trappc=163 frames=65 trail=0:0150,0:0160 segstart=0 input=A@100-100
```

Une ligne par piège distinct, avec :

- la trame de la cartouche ;
- le nombre de fois où il a été déclenché ;
- les captures (`trappc=163`, l'adresse invitée, et `frames=65`, en hexadécimal comme toute capture : l'invité avait compté 101 trames) ;
- la **piste** (*trail*), les blocs invités exécutés en dernier ;
- **`input=`** : les boutons depuis le dernier redémarrage (`segstart`), sous la forme qu'accepte `--input`. `v32sim --input='A@100-100' bin/gap.v32` atteint le même piège.

Le fichier de couverture :

```text
$ cat out/gap.blocks.txt
# demo blocks that ran (bank:address in hex, instructions executed)
# cart=gap.v32 fnv1a=46175B60
0:0150 2717
0:0160 3
```

Le rapport, raccourci :

```text
$ head -40 out/gap.trace.txt
# V32TRACE report, spec 1
# Written by v32sim 20270101-release (V32TRACE, the DesktopEmulator recorder's layout). Send this whole file.
...
labels: gap.labels.txt (4 labels, 2 translated blocks)
frames: total=400 boot=1 cart=399
...
[events]
frame 100: TRAP #1: trap
frame 159: cartridge restarted after the trap (restart 1)
TRAP #1 at frame 100: trap arch=demo, seen 1 time
  capture trappc=163
  capture frames=65
  regs: R0=163 R1=1 R2=FB R3=0 R4=0 R5=0 R6=100 R7=0 R8=0 R9=0 R10=0 R11=0 R12=0 R13=0 R14=3FFFFD R15=3FFFEF
  demo block trail (oldest first): 0:0150 0:0160
  V32 transfer trail (last 12, oldest first):
    _b0_0150+10 -> _b0_0150
    ...
    _b0_0150+7 -> _b0_0160
...
[input]
# gamepad 1, cart frames 0-398. Replay with: v32sim --input=@this_file --max-frames=399 (+ the BIOS logo) cart.v32
# restarts at cart frames: 159
V32_INPUT=A@100-102
```

Le rapport contient les registres au moment du piège, les derniers sauts en termes Vircon32, les entrées de toute la session (`--input=@out/gap.trace.txt` les rejoue), ainsi que des sections `[perf]` et `[hot spots]` qui laissent de côté les trames passées dans le piège. Soixante trames après le piège, v32sim a redémarré la cartouche, comme le demandait `resume`, si bien qu'une longue session peut recueillir plusieurs pièges. Si le même piège revient trois fois de suite, il cesse de redémarrer.

Une cartouche traduite peut perdre des trames de la console, si bien que les trames de `input=` ne sont pas celles de l'invité. Une ligne `inputclock ADDR` dans le fichier meta désigne un mot de RAM qui compte les trames de l'invité, et `[input]` donne alors aussi les boutons selon ce mot : `V32_INPUT_CLOCK=` et, avec la spécification 2.5 (nécessite v32sim 20261213-dev ou plus récent), `V32_INPUT_READS=`, les trames de l'invité dont la lecture de la manette a eu lieu pendant que chaque bouton était tenu. Ici, ce mot est le compteur de trames de `gap` :

```text
$ echo 'inputclock 100' >> bin/gap.v32trace.meta
$ v32sim -r -q --fast --max-frames=400 --input='A@100-102' --v32trace=out/clock bin/gap.v32 </dev/null
...
$ grep '^V32_INPUT' out/clock.trace.txt
V32_INPUT=A@100-102
V32_INPUT_CLOCK=A@101-101
V32_INPUT_READS=A@101-101
```

Une seule trame de l'invité : il a cessé de compter quand le piège s'est déclenché. Depuis ces mêmes versions, la section `[perf]` énumère toutes les séries de trames perdues, quel qu'en soit le nombre.

La disposition du rapport est la même que celle du DesktopEmulator modifié, si bien qu'un joueur qui tombe sur un piège dans l'émulateur et un développeur qui le rejoue dans v32sim envoient le même genre de fichier. Les programmes doivent lire `traps.txt` et `blocks.txt`, dont la spécification fixe le format ; le rapport est destiné aux humains.

## Résumé

| Pour | Utilisez |
|---|---|
| voir les valeurs Lua comme en Lua | `-L lua`, puis `locals`, `print/s` |
| lire une valeur v32lua à la main | un flottant est un nombre, `0xFF8xxxxx` une table, `0xFFCxxxxx` une chaîne, à `xxxxx` |
| suivre le tas de v32lua | `--heap` (une ligne par trame ; `HEAP PEAK`, `HEAP END`) |
| trouver la ligne qui alloue | `label 0x00000000 heap_top`, `watch heap_top > LIMIT name`, `bt` |
| nommer un niveau de l'environnement d'exécution affiché comme `??` | chercher son adresse dans `obj/NAME.vbin.sym` |
| arrêter une fuite à chaque trame | `--#gc arena` avec `arena.mark()` / `arena.release()`, ou construire la chaîne une seule fois |
| noms C pour une cartouche éloignée de sa compilation | `--debug-dir=DIR`, ou `--symbol-file=NAME.asm.sym` pour les globales seulement |
| enregistrer ce qu'un programme dit au GPU et au SPU | `--gpu-trace=FILE`, `--spu-trace=FILE` |
| écouter ce que donne une exécution | `--audio=FILE` |
| lire une trace | `--trace-dump=FILE`, puis `grep` et `awk` |
| enregistrer les pièges d'une cartouche traduite | `--v32trace=PREFIX`, avec les fichiers `.v32trace.meta` et `.labels.txt` du traducteur |
| rejouer un piège | le `input=` de `traps.txt` avec `--input`, ou `--input=@PREFIX.trace.txt` |

Le chapitre 17 porte sur les outils autour de v32sim : les scripts d'aide, les outils oracles construits sur la logique propre de la console (y compris le rejoueur de traces), et que faire quand v32sim et l'émulateur ne sont pas d'accord.

---

← [15. La carte mémoire et v32dev](15-the-memory-card-and-v32dev.fr.md) · [Index](README.fr.md) · [17. La boîte à outils et l'oracle](17-the-toolbox-and-the-oracle.fr.md) →
