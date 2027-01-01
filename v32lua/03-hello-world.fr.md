[English](03-hello-world.md) | [Español](03-hello-world.es.md) | **Français**

# 3. Bonjour, le monde : votre première cartouche

Dans ce chapitre, vous construisez trois petites cartouches, chacune un peu plus riche que
la précédente, et vous suivez chacune d'elles à travers toute la chaîne d'outils : un programme
`main()` qui affiche du texte, un programme `game_loop()` qui déplace un carré
avec la croix directionnelle, et une version qui dessine un sprite à partir d'une image PNG. En
chemin, vous lirez chaque fichier qu'écrit le compilateur.

Il vous faut les outils du [chapitre 2](02-installing.fr.md), avec la
[liste de vérification](02-installing.fr.md#vérifiez-votre-installation) entièrement validée.

Les sources terminées se trouvent dans [examples/hello/](examples/hello/) ; les
listings ci-dessous sont les programmes complets.

## Sommaire

- [Préparer un dossier](#préparer-un-dossier)
- [Un programme minimal : main()](#un-programme-minimal--main)
- [Compilez-le](#compilez-le)
- [Regardez ce qu'a écrit le compilateur](#regardez-ce-qua-écrit-le-compilateur)
- [Construire la cartouche](#construire-la-cartouche)
- [Lancez-la](#lancez-la)
- [main() ou game_loop()](#main-ou-game_loop)
- [Ajouter une texture](#ajouter-une-texture)
- [Et ensuite](#et-ensuite)

## Préparer un dossier

Créez un dossier pour le projet et travaillez à l'intérieur. Tout ce qui se passe dans ce
chapitre a lieu dans ce seul dossier, ce qui garde la première compilation simple.
(Le [chapitre 4](04-build-pipeline.fr.md#organisations-de-projet) montre des organisations plus soignées
pour les projets plus grands.)

```sh
mkdir hello
cd hello
```

## Un programme minimal : main()

Créez `hello.lua` :

```lua
--#title "Hello Vircon32"
--#version "1.0"

-- La cartouche la plus simple : un main() qui dessine une ligne de texte à chaque
-- trame, indéfiniment.
function main()
    while true do
        ioports.gpu.clear("black")
        print(260, 170, "Hello, Vircon32!")
        system.wait()               -- fin de trame : attendre la suivante
    end
end
```

Voyons-le ligne par ligne.

- **`--#title "Hello Vircon32"`** et **`--#version "1.0"`** sont des *indications* :
  de simples commentaires pour Lua, mais v32lua les lit comme des réglages de
  la cartouche. Le titre et la version vont dans l'en-tête de la cartouche.
  Les deux sont optionnels : sans titre, v32lua utilise le nom du fichier
  (`hello`) et la version vaut `1.0` par défaut.
- **`function main()`** est le point d'entrée du programme. Une fois que la
  console a démarré votre cartouche, le code de démarrage du compilateur prépare
  la mémoire puis *appelle `main()`*. Quand `main()` se termine, le CPU
  s'arrête.
- **`while true do ... end`** est la boucle de jeu, écrite à la main. Un
  programme qui se terminerait immédiatement n'afficherait rien.
- **`ioports.gpu.clear("black")`** efface l'écran avec une couleur. C'est
  un intrinsèque : il se compile en deux instructions qui écrivent dans le port de couleur
  d'effacement du GPU et dans son port de commande. Les noms `"black"`,
  `"white"`, `"red"`, `"green"` et `"blue"` sont intégrés, et d'autres
  formes existent (chapitre [7](07-graphics.fr.md)).
- **`print(260, 170, "Hello, Vircon32!")`** dessine du texte à la position
  x = 260, y = 170, avec la police intégrée du BIOS de la console. Remarquez
  l'ordre : la position vient **d'abord**, puis la valeur. Ce n'est pas
  le cas du `print` du Lua standard (ni du `print` de PICO-8, dont
  l'ordre est encore différent). On peut afficher n'importe quoi : un nombre est converti
  comme le ferait `tostring`.
- **`system.wait()`** exécute l'instruction `WAIT` du CPU : s'arrêter jusqu'au
  début de la trame suivante. La console tourne à 60 trames par seconde, donc
  cette boucle s'exécute 60 fois par seconde : effacer, dessiner, attendre. Sans le
  `wait`, la boucle tournerait aussi vite qu'elle le pourrait et la trame ne serait
  pas affichée à un rythme régulier. v32lua avertit même si `main()` ne contient pas de
  `WAIT`.

> [!NOTE]
> L'écran fait **640 x 360** pixels, avec l'origine (0, 0) en
> haut à gauche ; x augmente vers la droite, y augmente vers le bas. Le texte ci-dessus est
> placé à peu près au milieu de l'écran ; ajustez les nombres à votre goût.

## Compilez-le

```sh
v32lua hello.lua
```

Sans `-o`, la sortie est écrite à côté de la source, avec l'extension
changée. v32lua n'affiche rien quand tout va bien. (Ajoutez `-v` pour voir ses
cinq étapes : analyseur lexical, préprocesseur, analyseur syntaxique, analyseur sémantique, émetteur.) Listez le
dossier :

```sh
ls
```

```text
Make.bat  Make.sh  hello.asm  hello.lua  hello.xml  helloOpt.xml
```

Cinq nouveaux fichiers sont apparus avec une seule commande : le programme, la définition
de la cartouche, son jumeau pour l'optimiseur, et deux scripts de compilation. Regardons
chacun d'eux.

## Regardez ce qu'a écrit le compilateur

### `hello.asm` : le programme

C'est le programme en **langage d'assemblage** Vircon32, un fichier texte
d'instructions. Au moment de la rédaction, celui-ci fait environ **3 700 lignes et
120 Ko** pour un programme de trois lignes, ce qui surprend. La raison est
que le compilateur ajoute à la fin du fichier, sous forme de texte en assembleur, les morceaux de sa *bibliothèque d'exécution*
que le programme utilise : l'allocateur du
tas, la conversion des nombres en texte, la gestion des chaînes, la mécanique de `print`
et ainsi de suite. Seules les routines que votre programme peut atteindre sont conservées, comme
le ferait un éditeur de liens (depuis v32lua `20261213-dev` ; avant, le même fichier faisait
12 000 lignes). Votre propre code tient en quelques dizaines de lignes vers le haut ; le reste est
l'environnement d'exécution. Le programme assemblé, `hello.vbin`, fait 16 Ko.

Vous n'avez pas besoin de le lire, mais y jeter un œil une fois démystifie le compilateur.
Le fichier commence par des définitions (la carte de la mémoire de vos globales, et les
valeurs d'étiquette du NaN-boxing), puis le vecteur d'entrée :

```text
__v32lua_layout_ok:
    CALL  __global_scope_initialization  ; Run top-level setups first
    CALL  __function_main ; Execute main execution cycle
    HLT   ; Safe-guard halt
```

et, plus bas, votre fonction `main()` traduite en instructions :

```text
__function_main:
    PUSH  BP
    MOV   BP, SP
    ISUB  SP, 14 ; Reserve stack for locals + spills
    ...
__main_while_start_0:
    ;; --- Intrinsic: ioports.gpu.clear() ---
    MOV   R2, 0xFF000000 ; Preset color 'black'
    OUT   GPU_ClearColor, R2
    OUT   GPU_Command, GPUCommand_ClearScreen
    ...
    ;; --- Intrinsic: print(x, y, value) ---
    MOV   R2, 0x43820000 ; 260
    CFI   R2 ; Convert X to hardware integer
    ...
    CALL  __builtin_print
    IADD  SP, 3 ; Clean up x, y, and string from the stack
    WAIT
    JMP   __main_while_start_0
```

Comparez-le au Lua. `clear("black")` fait deux instructions `OUT`,
et une boucle `while true` est un saut vers le début. La constante
`0x43820000` est le nombre 260 stocké sous forme de `float32` : chaque nombre
Lua est un flottant, et `CFI` (« convert float to integer »)
le transforme en l'entier qu'attend le port du GPU. La référence du
matériel explique le jeu d'instructions dans [Jeu d'instructions de
Vircon32](../asmref.fr.md#jeu-dinstructions-vircon32--vue-par-catégorie).

### `hello.xml` : la définition de la cartouche

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello Vircon32" version="1.0" />
<binary path="hello.vbin" />
<textures />
<sounds />
</rom-definition>
```

C'est le fichier que lit `packrom`. Il indique de quel type de ROM il s'agit (une
`cartridge` ; l'autre type est un `bios`), le titre et la version tirés de vos
indications, le binaire du programme à inclure (`hello.vbin`, qui n'existe pas
encore : c'est l'assembleur qui le produit) et les listes de textures et de sons, ici
toutes deux vides.

### `helloOpt.xml` : le jumeau de l'optimiseur

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello Vircon32 [optimized]" version="1.0" />
<binary path="helloOpt.vbin" />
<textures />
<sounds />
</rom-definition>
```

Le même, sauf qu'il nomme `helloOpt.vbin` et que son titre se termine par `
[optimized]`. Si vous avez `v32opt`, la compilation produit une seconde cartouche,
plus rapide, à partir de l'assembleur optimisé, et c'est ce fichier qui la décrit ; le
titre différent vous permet de distinguer les deux sur une carte mémoire ou dans un
menu. v32lua écrit toujours le jumeau, que vous ayez ou non
l'optimiseur. Le [chapitre 4](04-build-pipeline.fr.md#le-jumeau-optimisé) donne les
détails et explique comment changer le titre.

### `Make.sh` et `Make.bat` : les scripts de compilation

`Make.sh` est un script shell pour Linux et macOS ; `Make.bat` est son
jumeau pour Windows. Chacun refait toute la compilation de ce projet :

```sh
#!/bin/bash
# Generated by v32lua 20270101-release for hello.lua.
# Edit freely: v32lua leaves a Make.sh it did not write alone, and
# --no-build-scripts stops it writing these.

# work from the folder this script is in
cd -- "$(dirname -- "${BASH_SOURCE[0]:-$0}")" || exit 1

...                      # abort_build and need_tool

V32LUA="${V32LUA:-v32lua}"
need_tool "$V32LUA"
ASSEMBLER="${ASSEMBLER:-assemble}"
need_tool "$ASSEMBLER"
PACKROM="${PACKROM:-packrom}"
need_tool "$PACKROM"

...                      # is v32opt there?  (HAVE_OPT)

# create the output folders, since the development tools will not
mkdir -p bin
# an optimized cartridge from an earlier build is not current: it is made again below, or not at all
rm -f bin/helloOpt.v32

echo
echo Compile the Lua code
echo --------------------------
"$V32LUA" --no-build-scripts -o hello.asm hello.lua || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$V32OPT" -L lua $V32OPT_FLAGS -o helloOpt.asm hello.asm || { echo "warning: v32opt failed -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
fi

echo
echo Assemble the ASM code
echo --------------------------
"$ASSEMBLER" hello.asm -o hello.vbin || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$ASSEMBLER" helloOpt.asm -o helloOpt.vbin || { echo "warning: the optimized code did not assemble -- skipping the optimized (Opt) build"; HAVE_OPT=0; }
fi

echo
echo Pack the ROM
echo --------------------------
"$PACKROM" hello.xml -o bin/hello.v32 || abort_build
if [ "$HAVE_OPT" = 1 ]; then
    "$PACKROM" helloOpt.xml -o bin/helloOpt.v32 || { echo "warning: the optimized cartridge was not packed"; rm -f bin/helloOpt.v32; }
fi

echo
echo BUILD SUCCESSFUL
```

Les lignes qui comptent sont les trois appels d'outils : de nouveau `v32lua` (avec
`--no-build-scripts`, pour qu'une compilation lancée depuis le script ne réécrive jamais le
script), puis `"$ASSEMBLER" hello.asm -o hello.vbin` (l'assembleur est
`assemble`, sauf si vous [en choisissez un autre](04-build-pipeline.fr.md#choisir-lassembleur)),
puis `"$PACKROM" hello.xml
-o  bin/hello.v32`. Tout le reste est de l'intendance : se placer dans le
dossier du script (pour que vous puissiez le lancer de n'importe où), vérifier que
les outils sont installés, et créer le dossier `bin/`, puisque `packrom` ne le
créera pas. Chacun des trois est suivi de `|| abort_build`, si bien qu'un échec
arrête la compilation avec `BUILD FAILED`.

Les lignes sous `if [ "$HAVE_OPT" = 1 ]` ne s'exécutent que si `v32opt` est installé :
elles optimisent `hello.asm` en `helloOpt.asm`, l'assemblent, et empaquettent
`helloOpt.xml` en `bin/helloOpt.v32`. Un échec à ce niveau n'est qu'un avertissement,
et la cartouche normale est quand même construite. Sans `v32opt`, le script affiche
`note: v32opt not used -- skipping the optimized (Opt) build`. `NO_OPT=1
./Make.sh` saute le jumeau, et `V32OPT_FLAGS` change les options de l'optimiseur
(`-O3` par défaut ; `-L lua` est toujours ajouté) : voir le [chapitre
4](04-build-pipeline.fr.md). Un ancien `bin/helloOpt.v32` est d'abord supprimé, si bien qu'un
jumeau présent après la compilation est toujours celui du moment.

`Make.bat` fait la même chose avec la syntaxe de Windows (`where` au lieu de `command
-v`, `|| goto  :failed` au lieu de `|| abort_build`, chemins avec des barres obliques inverses, fins de ligne CR
LF). Le [chapitre 4](04-build-pipeline.fr.md#scripts-de-compilation-générés)
traite les deux en détail, y compris la façon de conserver vos propres modifications.

## Construire la cartouche

Lancez le script :

```sh
./Make.sh            # Linux, macOS
```

```bat
Make.bat             :: Windows
```

(Si le shell répond « permission denied », utilisez une fois `bash  Make.sh`.) Vous
devriez voir les titres d'étape qu'affiche le script, dans cet ordre :

```text
Compile the Lua code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

avec entre eux les éventuels messages de chaque outil. Quand cela se termine par
`BUILD  SUCCESSFUL`, vous avez `hello.vbin` (le programme assemblé) et
`bin/hello.v32` (la cartouche), plus `bin/helloOpt.v32` si l'optimiseur
a tourné.

Si une étape échoue, le script s'arrête à cet endroit et affiche `BUILD FAILED` ; le
message de l'outil qui a échoué se trouve juste au-dessus. Quelques cas sont traités dans
le [Dépannage](02-installing.fr.md#dépannage).

Vous pouvez aussi faire les trois étapes vous-même, et c'est ainsi qu'il faut
se les représenter :

```sh
v32lua hello.lua                  # hello.asm, hello.xml, helloOpt.xml
assemble hello.asm -o hello.vbin  # le programme, sous forme binaire
packrom hello.xml -o hello.v32    # la cartouche
```

## Lancez-la

Démarrez l'émulateur Vircon32 et chargez `bin/hello.v32` avec sa commande *load
cartridge* (les menus diffèrent selon les versions et les plateformes ;
consultez la documentation de l'émulateur). La console démarre en affichant le logo du
BIOS, puis votre cartouche se lance : un écran noir avec le texte
« Hello, Vircon32! ».

Si vous avez installé `v32sim`, l'alternative sans affichage est :

```sh
v32sim -r bin/hello.v32
```

qui exécute la cartouche en mode texte, sans fenêtre, jusqu'à ce que vous appuyiez sur
Ctrl-C. Sa documentation décrit aussi une exécution scriptée qui s'arrête
d'elle-même et enregistre une capture d'écran après une trame donnée, ce qui permet de regarder
la sortie sans l'émulateur :

```sh
v32sim -r -q --fast --max-frames=600 --screenshot-at=60 bin/hello.v32 </dev/null
```

(Le logo du BIOS dure environ 250 trames, que `--max-frames` compte aussi,
et la trame de la capture se compte à partir du démarrage de votre cartouche ;
l'image est écrite sous le nom `v32sim-shot-00060.png`.) Le chapitre
[16](16-advanced-features.fr.md) montre comment utiliser `v32sim` pour parcourir le
code pas à pas.

> [!NOTE]
> Les documents décrivent la version de v32lua `20270101-release` ; vérifiez
> `v32lua --version`.

## main() ou game_loop()

Le premier programme utilisait `main()` et sa propre boucle `while`. v32lua offre
une seconde façon, généralement plus pratique, de structurer un programme.

```lua
--#title "Hello Loop"
--#version "1.0"

-- La même idée avec game_loop() : le compilateur ajoute la boucle et le
-- WAIT. init() s'exécute une fois avant la première trame.
local x, y
local SPEED = 3

function init()
    x = 312
    y = 172
end

function game_loop()
    if btn(0) then x = x - SPEED end    -- 0 = gauche
    if btn(1) then x = x + SPEED end    -- 1 = droite
    if btn(2) then y = y - SPEED end    -- 2 = haut
    if btn(3) then y = y + SPEED end    -- 3 = bas

    ioports.gpu.clear(0, 0, 48)         -- bleu foncé, à partir des composantes
    rectfill(x, y, x + 15, y + 15, rgba(255, 200, 0))
    print(8, 8, "Use the D-pad.")
    print(8, 24, system.frames)         -- un nombre s'affiche sans construire de chaîne
end
```

Enregistrez-le sous `hello_loop.lua` et compilez-le de la même façon (`v32lua
hello_loop.lua`, puis `./Make.sh`). Le script de compilation généré s'appelle toujours
`Make.sh`, si bien que compiler un second programme dans le même dossier
le réécrit pour le nouveau programme, car il porte la marque de v32lua (voir le
[chapitre 4](04-build-pipeline.fr.md#règles-de-régénération)). Un programme par
dossier évite la surprise.

Ce qui a changé :

- **`game_loop()`** remplace `main()` et le `while`. Le compilateur
  écrit la boucle pour vous : il appelle votre fonction, exécute `WAIT`, et
  revient au début, indéfiniment. Vous pouvez le voir dans l'assembleur généré :

  ```text
  __start:
      CALL  __function_game_loop ; Execute game loop tick
      WAIT
      JMP   __start
  ```

  Vous écrivez le travail *d'une seule trame* et n'appelez jamais
  `system.wait()`.
- **`init()`**, si vous la définissez, s'exécute exactement **une fois**, avant la
  première trame, après la mise en place des globales. C'est là que va la préparation
  qui ne se fait qu'une fois. Elle fonctionne aussi avec `main()`. (Le chapitre
  [6](06-game-loop-and-timing.fr.md) explique quand préférer l'une ou l'autre, et
  ce qui se passe si une trame prend trop de temps.)
- **L'état vit en dehors de la fonction.** `x`, `y` et `SPEED` sont
  déclarées au niveau supérieur du fichier avec `local`. Un `local` de niveau supérieur
  est stocké comme une globale, dans un mot fixe de la RAM, si bien qu'il garde sa
  valeur d'une trame à l'autre ; c'est l'endroit normal pour garder l'état du jeu.
- **`btn(id)`** est vrai tant qu'un bouton est maintenu : 0 gauche, 1 droite, 2 haut,
  3 bas. (La table complète, et `btnp()` qui ne réagit qu'une fois par appui, se trouvent au
  chapitre [8](08-input.fr.md).) L'émulateur les associe à votre clavier
  ou à votre manette.
- **`rectfill(x1, y1, x2, y2, color)`** dessine un rectangle plein. Les
  coins sont inclus, donc celui-ci fait 16 x 16 pixels. **`rgba(r, g, b)`**
  construit la couleur qu'attend le GPU à partir du rouge, du vert et du bleu, entre
  0 et 255.
- **`ioports.gpu.clear(0, 0, 48)`** est l'autre forme de `clear` :
  rouge, vert, bleu sous forme de composantes. L'écran est effacé à chaque trame,
  car le GPU dessine par-dessus ce qui est déjà là.
- **`print(8, 24, system.frames)`** affiche le compteur de trames, que le
  matériel tient à jour. Un compteur de trames est un moyen pratique de voir que la boucle
  tourne.

> [!TIP]
> Le texte du score utilise un second `print` plutôt que
> `"Frame " .. system.frames`. Joindre des chaînes avec `..` crée une nouvelle
> chaîne sur le tas à chaque fois, et par défaut v32lua ne libère jamais la mémoire
> du tas. Afficher un simple nombre n'alloue rien. Le chapitre
> [13](13-memory-and-arenas.fr.md) explique cela et le remède.

Rien ne retient le carré sur l'écran : maintenez la gauche assez longtemps et il
sort par le bord. L'en empêcher est la première chose que vous ferez dans
le [tutoriel Pong](10-tutorial-pong.fr.md).

## Ajouter une texture

Les vrais jeux dessinent des images. Sur Vircon32, une image est une **texture** : un fichier PNG
converti au format `.vtex` de la console et stocké dans la cartouche. Vous dessinez une
**région** rectangulaire d'une texture.

### Créer une image

Il vous faut un PNG. Le dossier d'exemple contient un générateur, vous n'avez donc pas à en
dessiner un : [examples/hello/make_assets.py](examples/hello/make_assets.py)
écrit un vaisseau jaune de 32 x 32 sur fond transparent dans
`assets/ship.png` (copiez-le d'abord dans votre dossier). Il faut Python 3 et la bibliothèque Pillow (`pip
install pillow`). Ou prenez n'importe quel PNG ; les seules règles sont qu'il fasse
au plus 1024 x 1024 pixels, et que la transparence du PNG devient de la
transparence à l'écran.

```sh
python3 make_assets.py      # crée assets/ship.png ; ou copiez-y votre propre PNG
```

### Le programme

```lua
--#title "Hello Sprite"
--#version "1.0"
--#texture ship "assets/ship.png"

-- La texture 0 est ship.png. Une région est un rectangle d'une texture ;
-- ici, la région 0 est l'image 32x32 entière.
local x, y = 304.0, 164.0

function init()
    ioports.gpu.texture = ship
    ioports.gpu.region  = 0
    ioports.gpu.minX    = 0
    ioports.gpu.minY    = 0
    ioports.gpu.maxX    = 31
    ioports.gpu.maxY    = 31
    -- minX/minY placent aussi le point d'ancrage en (0, 0) : spr()
    -- positionne la région par son coin supérieur gauche.
end

function game_loop()
    if btn(0) then x = x - 3 end
    if btn(1) then x = x + 3 end
    if btn(2) then y = y - 3 end
    if btn(3) then y = y + 3 end

    ioports.gpu.clear(0, 0, 48)
    spr(0, x, y)
    print(8, 8, "Hello, sprite")
end
```

Deux nouveautés :

**L'indication `--#texture`.** `--#texture ship "assets/ship.png"` dit au
compilateur « cette cartouche contient une texture, appelée `ship`, faite à partir de ce
PNG ». Trois conséquences :

1. Le compilateur ajoute la texture au XML (ci-dessous).
2. `ship` devient une **constante contenant le numéro de la texture**. Les textures
   sont numérotées 0, 1, 2, ... dans l'ordre de leurs indications, donc `ship` vaut
   0. Vous n'écrivez jamais le numéro ; vous utilisez le nom.
3. Le script de compilation apprend que `assets/ship.png` doit être converti
   avec `png2vircon`.

**Définir et dessiner une région.** Une texture est une grande image et une
cartouche peut en contenir des centaines ; avant de dessiner, vous décrivez donc quel
rectangle vous voulez. Dans `init()` :

- `ioports.gpu.texture = ship` sélectionne la texture sur laquelle travailler ;
- `ioports.gpu.region = 0` sélectionne l'*emplacement de région 0* de cette texture
  (chaque texture a 4096 emplacements ; une région n'a aucun contenu tant que vous ne
  l'avez pas définie, alors définissez toujours une région avant de la dessiner) ;
- `minX`, `minY` fixent le coin supérieur gauche de la région et `maxX`, `maxY`
  son coin inférieur droit, en pixels de *texture*, bornes incluses (0 à 31 fait donc 32
  pixels).

Fixer `minX`/`minY` place aussi le *point d'ancrage* de la région (le point de
la région qui est placé à la position de dessin) sur ce même coin, si bien que
la région est positionnée par son coin supérieur gauche. Si vous voulez un autre point d'ancrage,
comme le centre, fixez `hotX` et `hotY` **après** `minX` et `minY`.

Dans `game_loop()`, **`spr(0, x, y)`** dessine la région 0 de la texture
sélectionnée avec son point d'ancrage à la position (x, y) de l'écran. C'est un raccourci pour
fixer la position de dessin et lancer la commande de dessin, et elle accepte aussi
des arguments facultatifs d'échelle, de rotation, de teinte et de mélange. La texture
et la région sélectionnées persistent dans l'état du GPU, c'est pourquoi `init()` peut les fixer
une seule fois ; `print()` et `rectfill()` utilisent temporairement la texture du BIOS
puis remettent votre sélection en place.

Le chapitre [7](07-graphics.fr.md) traite en détail des textures, des régions, des points d'ancrage,
de `spr()` et des modes de dessin, ainsi que du budget de pixels du GPU ; la
vue matérielle se trouve dans
[Textures et régions du GPU](../asmref.fr.md#textures-et-régions-du-gpu).

### Compilez et examinez les nouveaux fichiers

```sh
v32lua hello_sprite.lua
```

Le XML liste maintenant la texture :

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello Sprite" version="1.0" />
<binary path="hello_sprite.vbin" />
<textures>
    <texture path="ship.vtex" /> <!-- ship -->
</textures>
<sounds />
</rom-definition>
```

Remarquez le chemin : **`ship.vtex`**, et non `assets/ship.png`. Le XML nomme
le fichier *converti*, sans le dossier, et `packrom` le cherche
**à côté du XML**. Le commentaire en fin de ligne vous rappelle
à quelle indication il correspond. L'ordre des lignes `<texture>` est
l'ordre des indications, et c'est lui qui fait que `ship` vaut 0.

Le script de compilation a une nouvelle étape entre l'assemblage et l'empaquetage :

```sh
echo
echo Convert the textures and sounds
echo --------------------------
"$TEXCONV" assets/ship.png -o ship.vtex || abort_build
```

`TEXCONV` est `png2vircon` (ou [MEDIAtoVIRCON](04-build-pipeline.fr.md#autres-formats-de-médias--mediatovircon),
si vous l'avez et pas `png2vircon`). `png2vircon` lit votre PNG et écrit `ship.vtex` à côté du XML,
là où `packrom` l'attend. Lancez `./Make.sh` et toute la chaîne
produit `bin/hello_sprite.v32`. Chargez-la : un écran bleu foncé avec un
petit vaisseau que vous déplacez avec la croix directionnelle.

> [!TIP]
> Si vous modifiez l'image, relancez `Make.sh` ; il convertit le PNG
> à chaque fois. Un Makefile qui ne recompile que ce qui a changé est présenté au
> [chapitre 4](04-build-pipeline.fr.md#écrire-votre-propre-makefile).

## Et ensuite

Vous avez maintenant parcouru toute la boucle : écrire du Lua avec des indications,
compiler, convertir les ressources, assembler, empaqueter, lancer. Le reste de la série
détaille chaque étape.

- Vous voulez comprendre chaque indication et chaque détail du script de compilation ? Chapitre
  [4](04-build-pipeline.fr.md).
- Vous voulez savoir exactement quel Lua vous pouvez écrire ? Chapitre
  [5](05-lua-on-vircon32.fr.md).
- Vous voulez commencer à faire un jeu ? Les chapitres [6](06-game-loop-and-timing.fr.md)
  à [9](09-sound.fr.md) enseignent les éléments, et le
  [10](10-tutorial-pong.fr.md) les assemble.

---

← [2. Installation](02-installing.fr.md) · [Index](README.fr.md) · [4. La chaîne de compilation](04-build-pipeline.fr.md) →
