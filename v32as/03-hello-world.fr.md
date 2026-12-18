[English](03-hello-world.md) | [Español](03-hello-world.es.md) | **Français**

# 3. Bonjour, le monde

Dans ce chapitre, vous construisez quatre petites cartouches, chacune un peu plus élaborée que la précédente, et vous suivez la première à travers toute la chaîne d'outils **à la main** : l'assembler, écrire vous-même la définition XML de la cartouche, l'empaqueter, examiner chaque fichier produit. Ensuite, vous laissez `v32as` s'occuper de la paperasse (`--rom-xml`, puis `--build-scripts`), et vous poursuivez avec les autres : du texte dessiné avec la police intégrée de la console, un carré que vous déplacez avec la croix directionnelle, et un sprite issu d'une image PNG.

Il vous faut les outils du [chapitre 2](02-installing.fr.md), avec la [liste de vérifications](02-installing.fr.md#vérifiez-votre-installation) au vert. Vous lirez un peu d'assembleur avant que le chapitre [4](04-assembly-essentials.fr.md) l'ait correctement expliqué : chaque instruction est expliquée là où elle apparaît pour la première fois, et le chapitre 4 rassemble les idées.

Les sources terminées se trouvent dans [examples/hello/](examples/hello/) ; les listings ci-dessous sont les programmes complets. Ils ont été compilés et exécutés avec `v32sim` ; les captures d'écran en proviennent.

## Sommaire

- [Préparer un dossier](#préparer-un-dossier)
- [Un premier programme : effacer l'écran](#un-premier-programme--effacer-lécran)
  - [Le programme, ligne par ligne](#le-programme-ligne-par-ligne)
  - [L'assembler](#lassembler)
  - [À l'intérieur du fichier .vbin](#à-lintérieur-du-fichier-vbin)
  - [Un listing avec -T](#un-listing-avec--t)
  - [La définition de ROM, à la main](#la-définition-de-rom-à-la-main)
  - [L'empaqueter](#lempaqueter)
  - [Le fichier de cartouche](#le-fichier-de-cartouche)
  - [L'exécuter](#lexécuter)
  - [Laisser v32as écrire le XML](#laisser-v32as-écrire-le-xml)
  - [Laisser v32as écrire le script de compilation](#laisser-v32as-écrire-le-script-de-compilation)
- [Du texte avec la police du BIOS](#du-texte-avec-la-police-du-bios)
- [Déplacer un carré avec la manette](#déplacer-un-carré-avec-la-manette)
- [Ajouter une texture](#ajouter-une-texture)
- [Et ensuite](#et-ensuite)

## Préparer un dossier

Tout ce chapitre se déroule dans un seul dossier, qui contient les sources, tout ce que produisent les outils étant rangé dans deux dossiers à côté : **`obj/`** pour les produits intermédiaires (le `.vbin`, le XML, les textures et sons convertis) et **`bin/`** pour la cartouche finie. Faire le ménage se résume alors à `rm -rf bin obj`. (Le [chapitre 5](05-build-pipeline.fr.md#organisation-des-projets) traite de cette organisation et d'autres.) Les programmes de ce chapitre partagent trois petits fichiers d'inclusion qui se trouvent dans [examples/lib/](examples/lib/README.fr.md) ; le plus simple pour suivre est de travailler dans une copie de l'arborescence `examples`, dans son dossier `hello` :

```sh
cd examples/hello
```

Le premier programme n'inclut rien, vous pourriez donc aussi le taper dans un dossier vide.

## Un premier programme : effacer l'écran

La plus petite cartouche qui fasse visiblement quelque chose : elle remplit l'écran d'une seule couleur. Créez `clear.asm` (ou ouvrez [examples/hello/clear.asm](examples/hello/clear.asm)) :

```asm
; clear.asm : la plus petite cartouche utile, un écran d'une seule couleur
;
; Rien n'est inclus : les noms de ports (GPU_ClearColor, GPU_Command, ...)
; et GPUCommand_ClearScreen sont connus de l'assembleur lui-même.
;
; Les deux lignes suivantes décrivent la cartouche. Elles ne changent rien au programme ;
; v32as ne les lit que lorsqu'on lui demande la définition de ROM (--rom-xml).
%title   "Clear"
%version 1.0

_main:
    mov   R0, 0xFF400000            ; couleur 0xAABBGGRR : opaque, bleu = 0x40
    out   GPU_ClearColor, R0        ; la mémorise comme « la couleur d'effacement »

_frame:
    out   GPU_Command, GPUCommand_ClearScreen   ; remplit l'écran avec elle
    wait                            ; s'arrête jusqu'au début de la trame suivante
    jmp   _frame                    ; et recommence
```

### Le programme, ligne par ligne

- Les **commentaires** commencent par `;` et vont jusqu'à la fin de la ligne.
- **`%title` et `%version`** commencent par `%`, ce sont donc des *directives pour le préprocesseur de l'assembleur*, pas des instructions : elles ne produisent aucun code. Elles indiquent le nom de cette cartouche. Ignorez-les jusqu'à [Laisser v32as écrire le XML](#laisser-v32as-écrire-le-xml). (Le `assemble` officiel les refuse : `unsupported preprocessor directive "title"`. Ce sont une extension de `v32as`.)
- **`_main:`** est une *étiquette* : un nom pour un endroit du programme. Les étiquettes commencent par un tiret bas et se terminent, là où elles sont définies, par deux-points. `_main` n'a rien de spécial pour le CPU ; le CPU démarre au premier mot du programme, quel qu'il soit. C'est une convention pour « là où le programme commence », et une première étiquette à cet endroit rend le code plus lisible.
- **`mov R0, 0xFF400000`** copie le nombre `0xFF400000` dans le registre `R0`. Le CPU possède 16 registres généraux, de `R0` à `R15` ; voyez-les comme les variables propres du CPU. Le nombre est une *couleur* : le GPU lit les couleurs sous la forme `0xAABBGGRR`, quatre octets pour l'alpha (l'opacité), le bleu, le vert et le rouge. Un alpha de `FF` est totalement opaque, `40` est un bleu foncé, le reste vaut zéro. (L'hexadécimal, `0x...`, est la façon d'écrire des motifs de bits.)
- **`out GPU_ClearColor, R0`** écrit `R0` dans un *port d'E/S*. Un port est une prise numérotée de la console par laquelle le CPU communique avec ses autres puces. `GPU_ClearColor` est un nom pour le numéro du port « couleur d'effacement » du GPU ; l'assembleur connaît tous les noms de ports. Écrire ici ne fait que *mémoriser* la couleur ; cela ne dessine rien.
- **`_frame:`** une autre étiquette, le début de la boucle exécutée à chaque trame.
- **`out GPU_Command, GPUCommand_ClearScreen`** écrit une *commande* sur le port de commande du GPU. `GPUCommand_ClearScreen` est une constante qui désigne la commande numéro `0x10`. C'est ainsi que presque tout se fait sur cette console : préparer des valeurs dans des ports, puis écrire la commande qui les utilise. L'écran est rempli avec la couleur d'effacement.
- **`wait`** arrête le CPU jusqu'au début de la trame suivante. La console tourne à 60 trames par seconde, donc tout ce qui se trouve entre deux `wait` constitue le travail d'une trame. Sans lui, la boucle tournerait aussi vite que possible et l'image ne serait pas affichée à un rythme régulier. (Le chapitre [7](07-game-loop-and-timing.fr.md) est consacré à cela.)
- **`jmp _frame`** revient à l'étiquette. Le programme ne se termine jamais, comme un jeu.

Remarquez ce qui manque : pas de `main` appelé par quelque chose, pas de mise en place, pas de bibliothèque. Le BIOS a terminé son logo et a sauté à la première instruction de votre cartouche.

### L'assembler

```sh
v32as -o obj/clear.vbin clear.asm
ls -l obj/clear.vbin
```

```text
-rw-r--r-- 1 root root 44 Nov 28 14:40 obj/clear.vbin
```

`v32as` n'affiche rien quand tout va bien. `-o` nomme la sortie (sans lui, le fichier serait `clear.vbin` à côté du source) ; `v32as` crée le dossier `obj/` s'il n'existe pas. Un *VBIN* est « le programme assemblé », et rien d'autre : ni textures, ni titre. Il fait 44 octets : onze mots de 32 bits.

> [!TIP]
> Pour vérifier qu'il ne s'est rien passé de particulier, demandez le même fichier à l'assembleur officiel. `v32as` écrit les mêmes octets que `assemble`, mais `assemble` ne sait pas lire les deux lignes `%` ; retirez-les donc d'abord :
>
> ```sh
> grep -v '^%' clear.asm > pure.asm
> assemble pure.asm -o official.vbin
> cmp official.vbin obj/clear.vbin && echo identical
> ```
>
> ```text
> identical
> ```

### À l'intérieur du fichier .vbin

Regardez les mots, de quatre octets chacun, avec `od` :

```sh
od -A d -t x4 obj/clear.vbin
```

```text
0000000 2d323356 4e494256 00000008 4e000000
0000016 ff400000 60000202 62000200 00000010
0000032 04000000 0a000000 20000003
0000044
```

(`od` affiche chaque mot de 32 bits avec l'octet de poids faible en premier ; le premier mot, `2d323356`, correspond aux octets `56 33 32 2d` = `V32-`.) Lecture :

| Mots | Valeur | Signification |
|---|---|---|
| 1-2 | `2d323356 4e494256` | le texte `V32-VBIN` : une signature |
| 3 | `00000008` | le nombre de mots de programme qui suivent : 8 |
| 4... | `4e000000 ff400000` | `mov R0, 0xFF400000` : un mot d'instruction, puis sa constante (l'*immédiat*) |
|  | `60000202` | `out GPU_ClearColor, R0` |
|  | `62000200 00000010` | `out GPU_Command, GPUCommand_ClearScreen` : instruction et immédiat `0x10` |
|  | `04000000` | `wait` |
|  | `0a000000 20000003` | `jmp _frame` : instruction et immédiat, l'*adresse* de `_frame` |

Une instruction fait donc **un mot, ou deux si elle a une constante** (un immédiat), et le programme n'est que ces mots, dans l'ordre. L'adresse de la dernière ligne, `0x20000003`, est l'adresse de `_frame` : la mémoire de la cartouche commence à `0x20000000`, `mov` occupe les mots 0 et 1, `out GPU_ClearColor, R0` le mot 2, donc `_frame` est au mot 3. *Les adresses sont des numéros de mots* : l'adresse qui suit une instruction est l'adresse courante plus sa taille en mots.

### Un listing avec -T

`-T` demande à `v32as` un *listing* au lieu d'un fichier : l'encodage de chaque instruction, avec son adresse quand vous indiquez où le programme est chargé (`-c` pour une cartouche) :

```sh
v32as -T -c clear.asm | head -n 12
```

```text
OFFSET:      0x20000000
instruction: 0x4E000000
immediate:   0xFF400000
-----------------------
OFFSET:      0x20000002
instruction: 0x60000202
-----------------------
OFFSET:      0x20000003
instruction: 0x62000200
immediate:   0x00000010
-----------------------
```

Prenez les deux premières pour voir comment le mot d'instruction est construit (la disposition se trouve dans le tableau du [format des instructions](../asmref.fr.md#format-des-instructions) : bits 31-26 l'opcode, bit 25 « a un immédiat », bits 24-21 le registre de destination, bits 20-17 le registre source, bits 13-0 le numéro de port pour `in` et `out`) :

- `0x4E000000` en binaire commence par `010011 1 0000...` : l'opcode `010011` est `mov`, le bit suivant (1) dit « un mot immédiat suit », et le champ du registre de destination vaut 0, donc `R0`. L'immédiat, `0xFF400000`, est la couleur.
- `0x60000202` commence par `011000 0 ...` : l'opcode `011000` est `out`, pas d'immédiat (la valeur provient d'un registre, champ du registre source à 0, `R0`), et les 14 bits de poids faible, `0x202`, sont le numéro de port : **`GPU_ClearColor` est le port `0x202`**. Le [tableau des ports du GPU](../asmref.fr.md#gpu) liste tous les ports.

Le listing montre aussi que `out GPU_Command, GPUCommand_ClearScreen` fait deux mots, `0x62000200` (opcode `out`, indicateur d'immédiat positionné, port `0x200`) et l'immédiat `0x10` : `out` peut envoyer soit un registre, soit une constante. Vous utiliserez de nouveau `-T` au chapitre [15](15-debugging.fr.md).

### La définition de ROM, à la main

Une cartouche est plus qu'un programme. Elle contient aussi les textures et les sons, ainsi qu'un titre. L'outil qui les assemble, `packrom`, lit un petit fichier XML qui liste les éléments. Écrivez-le vous-même (c'est [examples/hello/clear.romdef](examples/hello/clear.romdef)) :

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Clear" version="1.0" />
    <binary path="obj/clear.vbin" />
    <textures />
    <sounds />
</rom-definition>
```

(Je lui ai donné l'extension `.romdef` pour qu'il ne soit pas confondu avec les fichiers `.xml` que `v32as` écrira dans un instant pour le même programme, ni supprimé avec eux. Le nom du fichier n'a aucune importance pour `packrom`.)

- **`<rom type="cartridge" ...>`** : le type de ROM. Une `cartridge` est un jeu ; l'autre type, `bios`, est le programme de démarrage de la console. `title` est le nom stocké dans la cartouche (jusqu'à 63 caractères). `version` est la version propre de la cartouche, `MAJOR.MINOR`.
- **`<binary path="obj/clear.vbin" />`** : le programme. (Le fichier est dans le dossier `obj/`, et ce XML se trouve à côté de `clear.asm`.) Le chemin est **relatif au fichier XML**, et le fichier doit exister : c'est l'assembleur qui le produit.
- **`<textures />`, `<sounds />`** : les listes de textures et de sons. Toutes deux sont vides pour l'instant. Pour chaque entrée, vous écririez `<texture path="ship.vtex" />` : le fichier *converti*, pas le PNG. L'ordre compte : la première texture porte le numéro 0.

### L'empaqueter

```sh
mkdir -p bin
packrom -v clear.romdef -o bin/clear.v32
```

```text
loading ROM definition from input file
packing ROM contents into output file
packing successful
```

(`-v` signifie « verbeux » ; sans lui, `packrom` n'affiche rien.) `packrom` ne crée pas le dossier `bin/`, d'où le `mkdir` : **aucun des outils officiels ne crée de dossier**. Vous avez maintenant une cartouche :

```sh
ls -l bin
```

```text
-rw-r--r-- 1 root root 172 Nov 28 09:49 clear.v32
```

### Le fichier de cartouche

172 octets : un en-tête de 128 octets, puis le programme, octet pour octet le fichier `.vbin` de 44 octets. Voici l'en-tête, 32 mots :

```sh
od -A d -t x4 -w16 -N 128 bin/clear.v32
```

```text
0000000 2d323356 54524143 00000001 00000000
0000016 61656c43 00000072 00000000 00000000
0000032 00000000 00000000 00000000 00000000
*
0000080 00000001 00000000 00000000 00000000
0000096 00000080 0000002c 000000ac 00000000
0000112 000000ac 00000000 00000000 00000000
```

| Décalage (octets) | Valeur | Signification |
|---|---|---|
| 0 | `V32-CART` | signature d'une cartouche (`V32-BIOS` pour un BIOS) |
| 8, 12 | `1`, `0` | la version et la révision de Vircon32 pour lesquelles la cartouche a été faite |
| 16 | `Clear` | le titre, en texte, 64 octets, complété par des zéros (ici les octets `43 6c 65 61 72`, affichés à l'envers par `od` : `61656c43 00000072`) |
| 80, 84 | `1`, `0` | la version et la révision propres de la cartouche (`<rom version="1.0">`) |
| 88, 92 | `0`, `0` | nombre de textures et nombre de sons |
| 96, 100 | `0x80`, `0x2c` | **où se trouve le programme** (octet 128, juste après l'en-tête) et **sa taille** (44 octets) |
| 104, 108 | `0xac`, `0` | où se trouvent les textures (juste après le programme) et leur taille : aucune |
| 112, 116 | `0xac`, `0` | où se trouvent les sons, et leur taille : aucune |

L'ensemble est disposé ainsi : `[header][program][textures...][sounds...]`, sans espace, et c'est décrit dans [ROM V32 empaquetée](../asmref.fr.md#rom-v32-empaquetée). Une cartouche n'est rien de plus.

### L'exécuter

**Dans l'émulateur officiel.** Lancez-le (le programme s'appelle `Vircon32`), puis utilisez *Cartridge, Load cartridge...* pour ouvrir `bin/clear.v32` et *Console, Power ON* ; ou passez le fichier sur la ligne de commande, et la console s'allume d'elle-même :

```sh
Vircon32 bin/clear.v32
```

La console démarre en passant par le logo du BIOS, puis votre cartouche se lance : un écran bleu foncé.

**Dans v32sim, sans fenêtre.** Si vous avez installé `v32sim`, vous pouvez exécuter la cartouche sans fenêtre et lui faire enregistrer une capture d'écran :

```sh
BIOS=/usr/local/Vircon32/Emulator/Bios/StandardBios.v32      # ou là où se trouve le vôtre
v32sim -B $BIOS --fast -q -r -x --max-frames=700 --screenshot-at=30 --screenshot-file=shot-%d.png bin/clear.v32 </dev/null
```

```text
[screenshot] frame 30: wrote shot-30.png
```

Signification des options : `-B` nomme le fichier du BIOS ; `--fast` exécute aussi vite que possible au lieu du temps réel ; `-q` signifie « silencieux, pour les scripts » ; `-r` lance l'exécution au lieu d'attendre des commandes du débogueur ; `-x` fait que le code de sortie indique comment le programme s'est terminé (2 signifie « arrêté à la limite de trames », ce que nous avons demandé avec `--max-frames`) ; `--screenshot-at=30` prend une image après la 30e trame de la cartouche ; `</dev/null` ne lui donne aucune entrée. **La trame 0 est la première trame de la cartouche**, après le logo du BIOS (qui prend environ 250 trames, et `--max-frames` les compte aussi, d'où la marge de `--max-frames=700`). L'image est un simple PNG de 640 x 360 : un écran de `0xFF400000`.

### Laisser v32as écrire le XML

Vous avez écrit un fichier XML une fois, vous savez donc ce qu'il contient. L'écrire à la main pour chaque jeu, et le garder synchronisé avec l'assembleur, serait une corvée, et une source facile d'erreurs (le numéro d'une texture dans le programme doit correspondre à sa position dans le XML). `v32as` peut l'écrire à partir du source : c'est à cela que servent les lignes `%title` et `%version` de `clear.asm`.

```sh
v32as --rom-xml obj/clear.xml -o obj/clear.vbin clear.asm
cat obj/clear.xml
```

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Clear" version="1.0" />
    <binary path="clear.vbin" />
    <textures>
    </textures>
    <sounds>
    </sounds>
</rom-definition>
```

C'est le même que le vôtre, aux espaces près et au chemin près : le XML généré se trouve dans `obj/` à côté du `.vbin`, donc le chemin est simplement `clear.vbin` (les chemins sont relatifs au XML). Le titre et la version proviennent des directives, le binaire est le fichier que l'assembleur vient d'écrire, et les listes sont vides parce que le source n'a aucune ligne `%texture` ni `%sound`. `packrom obj/clear.xml -o bin/clear.v32` produirait désormais la même cartouche.

### Laisser v32as écrire le script de compilation

Encore une étape du même genre. `--build-scripts` écrit un script qui fait toute la compilation, pour que vous n'ayez qu'une commande à taper chaque fois que le source change :

```sh
v32as --build-scripts -o obj/clear.vbin clear.asm
ls . obj
```

```text
.:
Make.bat  Make.sh  clear.asm  clear.romdef  obj

obj:
clear.vbin  clear.xml  clearOpt.xml
```

`Make.sh` est un script shell pour Linux et macOS ; `Make.bat` est son jumeau pour Windows ; tous deux sont écrits à côté du source. (Il y a aussi `clearOpt.xml`, la définition d'une cartouche jumelle *optimisée* ; le chapitre [5](05-build-pipeline.fr.md#la-compilation-optimisée-opt) l'explique.) Lancez le script :

```sh
./Make.sh        # Linux, macOS ; sous Windows :  Make.bat
```

```text
Optimize the ASM code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

(Si le shell répond « permission denied », utilisez une fois `bash Make.sh`.) L'étape « Optimize the ASM code » n'est présente que si `v32opt` est installé ; sinon le script affiche `note: v32opt not used -- skipping the optimized (Opt) build` et continue sans elle. `Make.sh` crée `bin/` et `obj/` si nécessaire, assemble de nouveau, réécrit le XML et empaquette `bin/clear.v32`. Si une étape échoue, le script s'arrête à celle-ci et affiche `BUILD FAILED`, avec le message de l'outil en échec juste au-dessus. Le chapitre [5](05-build-pipeline.fr.md#scripts-de-compilation-générés) lit le script ligne par ligne. Pour l'instant, retenez que le script est régénéré par `v32as --build-scripts` ; *un programme par dossier* évite donc les surprises : compiler un autre programme avec `--build-scripts` dans le même dossier remplace `Make.sh` par celui de l'autre programme.

À partir d'ici, les programmes sont compilés exactement avec cette recette :

```sh
v32as --build-scripts -o obj/NAME.vbin NAME.asm && ./Make.sh
```

et exécutés avec `bin/NAME.v32`. `rm -rf bin obj Make.sh Make.bat` ramène le dossier à ses seuls sources et ressources.

## Du texte avec la police du BIOS

Sur Vircon32, le texte n'est que du dessin. Le BIOS contient une texture (numéro **-1**) qui renferme une police, une image de 10 x 20 pixels pour chaque caractère, et les images sont numérotées selon le code du caractère : la région `65` est `A`, la région `48` est `0`. Pour afficher `Hi`, vous dessinez la région 72 (`H`) à une certaine position, puis la région 105 (`i`) dix pixels plus à droite. Il n'y a pas d'instruction « print ». Une **région** est un rectangle d'une texture ; le [chapitre 8](08-graphics.fr.md#régions-et-points-dancrage) leur est consacré.

Voici un programme qui affiche deux lignes, dont l'une avec un compteur. Il utilise trois fichiers d'inclusion de [examples/lib/](examples/lib/README.fr.md) : [hw.inc](examples/lib/hw.inc) (des noms et de petites macros) en haut, et [text.asm](examples/lib/text.asm) (des routines qui dessinent des chaînes et des nombres) à la fin. Ils sont expliqués aux chapitres [6](06-preprocessor-and-macros.fr.md#une-bibliothèque-de-jeu) et [8](08-graphics.fr.md#texte) ; pour l'instant, contentez-vous de les utiliser. Créez `hello.asm` :

```asm
; hello.asm : du texte à l'écran avec la police du BIOS
%include "../lib/hw.inc"
%title   "Hello, text"
%version 1.0

_main:
_frame:
    CLEAR COLOR_DARKBLUE            ; efface la trame précédente

    mov   R1, 150                   ; y de la première ligne
    mov   R2, _greeting
    call  _print_centered           ; centrée sur l'écran de 640 pixels

    mov   R0, 200                   ; x de la deuxième ligne
    mov   R1, 200                   ; y
    mov   R2, _frames_label
    call  _print_string             ; renvoie R0 = le x après le texte
    in    R2, TIM_FrameCounter      ; le nombre de trames depuis le démarrage de la cartouche
    call  _print_int                ; le dessine en (R0, R1), juste après le libellé

    wait
    jmp   _frame

_greeting:
    string "Hello, Vircon32!"
_frames_label:
    string "frame counter: "

%include "../lib/text.asm"
```

Compilez-le et lancez-le :

```sh
v32as --build-scripts -o obj/hello.vbin hello.asm && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=30 --screenshot-file=shot-%d.png bin/hello.v32 </dev/null
```

![Hello, Vircon32! et un compteur de trames](images/hello-text.png)

Ce qui est nouveau :

- **`%include "../lib/hw.inc"`** colle un autre fichier à cet endroit. Le chemin est relatif à ce fichier. `hw.inc` ne contient aucun code propre, seulement des noms (`COLOR_DARKBLUE`, `SCREEN_W`, ...) et des *macros*. Une **macro** est un nom que l'assembleur remplace par plusieurs lignes ; ici `CLEAR COLOR_DARKBLUE` devient les trois lignes du programme précédent. Vous pouvez voir ce que fait une macro avec `-E -P`, qui affiche le source après le prétraitement :

  ```sh
  v32as -E -P hello.asm | grep -v '^ *;' | grep -v '^$' | head -n 5
  ```

  ```text
  _main:
  _frame:
      mov   R0, 0xFF400000
      out   GPU_ClearColor, R0
      out   GPU_Command, GPUCommand_ClearScreen
  ```

  (Le chapitre [6](06-preprocessor-and-macros.fr.md) explique comment écrire les vôtres. Les noms de macros s'écrivent en majuscules, pour qu'ils se distinguent des instructions.)

- **Deux étiquettes au même endroit.** `_main:` et `_frame:` désignent la même adresse. `_main` marque « là où le programme commence », `_frame` « le début de la boucle », et rien n'a encore besoin de s'exécuter avant la boucle.

- **`call _print_centered`** saute à une routine en retenant où revenir ; la routine se termine par `ret`. Une routine est l'endroit où mettre du code dont plusieurs endroits ont besoin. Le fonctionnement de `call` et `ret` est le sujet du chapitre [4](04-assembly-essentials.fr.md#sous-routines-et-pile) ; pour l'instant, une routine prend ses **arguments dans des registres** : `_print_string` veut `R0` = x, `R1` = y, `R2` = l'adresse de la chaîne, et `_print_int` veut le nombre dans `R2`. Le commentaire d'en-tête de chaque routine dans `text.asm` indique lesquels. (C'est la *convention de registres* de la série : arguments dans `R0`, `R1`, `R2`... ; un résultat dans `R0` ; une routine conserve tous les registres qu'elle ne renvoie pas.)

- **`string "Hello, Vircon32!"`** est une *directive de données* : elle place les caractères dans le programme, **un mot de 32 bits par caractère**, suivis d'un mot nul qui marque la fin. Il n'y a pas d'octets sur cette machine, donc un caractère occupe un mot entier. Une étiquette devant (`_greeting:`) donne un nom aux données, et `mov R2, _greeting` charge l'*adresse* du premier caractère. Les données se trouvent *après* le code : le CPU essaierait de les exécuter si le programme tombait dessus, et ici le `jmp _frame` garantit que ce n'est pas le cas.

- **`in R2, TIM_FrameCounter`** est l'inverse de `out` : il *lit* un port dans un registre. `TIM_FrameCounter` est le nombre de trames depuis la mise sous tension, **logo du BIOS compris**, c'est pourquoi la capture d'écran indique 281 à la trame 30 de la cartouche, et non 30.

Voici le cœur de `text.asm`, pour que « il n'y a pas d'instruction print » ne soit pas un mystère. C'est `_print_string` :

```asm
_print_string:
    push  R2
    push  R3
    mov   R3, -1
    out   GPU_SelectedTexture, R3       ; la texture du BIOS contient la police
    out   GPU_DrawingPointY, R1
_print_string_loop:
    mov   R3, [R2]                      ; le caractère suivant
    jf    R3, _print_string_done        ; 0 termine la chaîne
    out   GPU_SelectedRegion, R3        ; police du BIOS : numéro de région = code du caractère
    out   GPU_DrawingPointX, R0
    out   GPU_Command, GPUCommand_DrawRegion
    iadd  R0, 10                        ; chaque caractère fait 10 pixels de large
    iadd  R2, 1                         ; mot suivant = caractère suivant
    jmp   _print_string_loop
_print_string_done:
    pop   R3
    pop   R2
    ret
```

Sélectionner la texture du BIOS ; retenir le y de la ligne ; puis, pour chaque caractère : le lire (`mov R3, [R2]` : les crochets signifient « le mot à l'adresse contenue dans `R2` ») ; s'arrêter à zéro (`jf` signifie « saut si faux », c'est-à-dire si le registre vaut 0) ; sélectionner la région portant ce numéro ; fixer x ; ordonner au GPU de la dessiner ; avancer de 10 pixels vers la droite et passer au mot suivant. Les paires `push`/`pop` sauvegardent et restaurent les registres que la routine emprunte, pour que l'appelant ne les perde pas. C'est là tout le rendu de texte sur cette console, et le chapitre [8](08-graphics.fr.md#texte) s'appuie dessus.

## Déplacer un carré avec la manette

Un jeu lit les entrées, met à jour son état, dessine et attend. Voici le plus petit qui soit : un carré qui suit la croix directionnelle. Créez `square.asm` :

```asm
; square.asm : un carré que vous déplacez avec la croix directionnelle de la manette 0
%include "../lib/hw.inc"
%title   "Hello, square"
%version 1.0

; variables en RAM (un mot chacune, à partir de l'adresse 0)
%define VAR_X       0x00            ; bord gauche du carré, en pixels
%define VAR_Y       0x01            ; bord supérieur

; constantes
%define SIZE        40              ; le carré fait 40 x 40 pixels
%define SPEED       4               ; pixels par trame
%define MAX_X       600             ; SCREEN_W - SIZE
%define MAX_Y       320             ; SCREEN_H - SIZE

_main:
    mov   R0, 300                   ; démarre à peu près au milieu
    mov   [VAR_X], R0
    mov   R0, 160
    mov   [VAR_Y], R0

_frame:
    ; ---- mise à jour ----
    SELECT_PAD 0                    ; les ports INP_Gamepad* décrivent maintenant la manette 0
    mov   R5, [VAR_X]               ; R5 = x, R6 = y pour le reste de la trame
    mov   R6, [VAR_Y]

    in    R0, INP_GamepadLeft
    igt   R0, 0                     ; R0 = 1 tant que Left est maintenu, sinon 0
    jf    R0, _no_left
    isub  R5, SPEED
_no_left:
    in    R0, INP_GamepadRight
    igt   R0, 0
    jf    R0, _no_right
    iadd  R5, SPEED
_no_right:
    in    R0, INP_GamepadUp
    igt   R0, 0
    jf    R0, _no_up
    isub  R6, SPEED
_no_up:
    in    R0, INP_GamepadDown
    igt   R0, 0
    jf    R0, _no_down
    iadd  R6, SPEED
_no_down:

    imax  R5, 0                     ; garde le carré à l'écran
    imin  R5, MAX_X
    imax  R6, 0
    imin  R6, MAX_Y
    mov   [VAR_X], R5
    mov   [VAR_Y], R6

    ; ---- dessin ----
    CLEAR COLOR_DARKBLUE
    mov   R0, R5                    ; _fill_rect : R0 = x, R1 = y, R2 = l, R3 = h, R4 = couleur
    mov   R1, R6
    mov   R2, SIZE
    mov   R3, SIZE
    mov   R4, COLOR_YELLOW
    call  _fill_rect

    wait
    jmp   _frame

%include "../lib/draw.asm"
```

Compilez-le, puis lancez-le dans v32sim avec une manette scriptée (Right maintenu de la trame 10 à 40, puis Down de 50 à 70) :

```sh
v32as --build-scripts -o obj/square.vbin square.asm && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=100 --screenshot-file=shot-%d.png --input='Right@10-40,Down@50-70' bin/square.v32 </dev/null
```

![le carré jaune après un déplacement vers la droite puis vers le bas](images/hello-square.png)

Dans l'émulateur officiel, maintenez les touches fléchées. Ce qui est nouveau :

- **Les variables.** La position du carré doit être retenue d'une trame à l'autre, et les registres ne suffisent pas (chaque routine les utilise). Les variables résident en **RAM** : les premiers mots de la RAM, `0x00` et `0x01`, que le programme nomme avec `%define VAR_X 0x00`. Un `%define NAME value` fait remplacer `NAME` par la valeur partout où il apparaît. `mov [VAR_X], R0` stocke `R0` dans le mot de RAM à l'adresse 0 ; `mov R5, [VAR_X]` le recharge. **La RAM est remise à zéro à la mise sous tension**, et la pile se trouve en *haut* de la RAM, donc les adresses basses ne risquent rien. La raison pour laquelle une étiquette du programme ne peut pas servir de variable (la cartouche est en lecture seule) est expliquée au chapitre [4](04-assembly-essentials.fr.md#mémoire--ram-rom-et-variables).

- **Lire la manette.** Quatre manettes partagent un même jeu de ports, donc vous en *sélectionnez* d'abord une (`SELECT_PAD 0` écrit le port `INP_SelectedGamepad`) puis vous lisez les ports `INP_GamepadLeft`, `INP_GamepadUp`, etc. Une lecture ne renvoie pas 0 ou 1 mais un *nombre de trames* signé : positif tant que le bouton est maintenu (1 à la première trame), nul ou négatif tant qu'il est relâché. « Left est-il maintenu ? » revient donc à « le nombre est-il supérieur à zéro ? », c'est-à-dire `igt R0, 0` (supérieur entier : il remplace `R0` par 1 si `R0 > 0`, sinon par 0). Le [chapitre 9](09-input.fr.md#ce-que-renvoie-une-lecture) explique ces nombres.

- **Décider.** `jf R0, _no_left` signifie « si `R0` est faux (zéro), sauter à `_no_left` » : sauter l'instruction suivante quand Left n'est pas maintenu. Sinon `isub R5, SPEED` soustrait, en entiers, 4 de x. Un `if` en deux lignes.

- **Borner.** `imax R5, 0` rend `R5` au moins égal à 0 ; `imin R5, MAX_X` le rend au plus égal à 600. Ensemble, ils gardent le carré à l'intérieur de l'écran. (`MAX_X` est écrit en clair, 600 : l'assembleur ne fait pas d'arithmétique sur les constantes dans les opérandes, donc `SCREEN_W - SIZE` ne peut pas y être écrit. Le chapitre [6](06-preprocessor-and-macros.fr.md#définitions-et-expressions) montre comment le faire calculer par le préprocesseur.)

- **Un rectangle plein** est dessiné par `_fill_rect` de [draw.asm](examples/lib/draw.asm), qui prend x, y, la largeur, la hauteur et la couleur dans `R0` à `R4`. (La façon dont il y parvient avec une région d'un pixel de la texture du BIOS, étirée, est expliquée au chapitre [8](08-graphics.fr.md#rectangles).)

- **L'ordre de la trame** : lire les entrées, mettre à jour, `CLEAR`, dessiner, `wait`. L'écran doit être effacé à chaque trame, car le GPU dessine par-dessus ce qui s'y trouve déjà.

Le 4 de `SPEED` est en pixels par trame, donc le carré traverse la largeur de l'écran en 2,5 secondes. Les nombres de la capture d'écran tombent exactement comme le dit le programme : 31 trames de Right à 4 pixels depuis x = 300 placent le bord gauche à 424, et 21 trames de Down depuis y = 160 placent le haut à 244. C'est le genre de vérification que `v32sim` rend facile.

## Ajouter une texture

Les vrais jeux dessinent des images. Sur Vircon32, une image est une **texture** : un fichier PNG converti au format `.vtex` de la console et stocké dans la cartouche. Vous définissez ensuite des **régions** (des rectangles) de cette texture et vous les dessinez.

### Créer une image

Il vous faut un PNG. Le dossier d'exemple contient un générateur, vous n'avez donc pas à en dessiner un : [examples/hello/make_assets.py](examples/hello/make_assets.py) écrit la planche de sprites, une image de 64 x 32 avec un petit vaisseau et le même vaisseau avec la flamme de son moteur allumée, côte à côte, dans `assets/ship.png`. Il n'utilise que la bibliothèque standard de Python 3 (le PNG est écrit avec `zlib` et `struct`). Le PNG généré est aussi versionné, cette étape est donc facultative.

```sh
python3 make_assets.py
```

```text
wrote assets/ship.png (64 x 32)
```

Utilisez à la place n'importe quel PNG qui vous plaît ; les règles sont qu'il fasse au plus 1024 x 1024 pixels, et que la transparence du PNG devient de la transparence à l'écran.

### Le programme

`sprite.asm` est `square.asm` avec un sprite au lieu d'un rectangle. Voici les parties qui ont changé :

```asm
%title   "Hello, sprite"
%version 1.0
%texture TEX_SHIP "assets/ship.png"     ; TEX_SHIP devient la texture numéro 0

; régions de TEX_SHIP
%define REGION_PLAIN    0           ; le vaisseau
%define REGION_FLAME    1           ; le vaisseau avec son moteur allumé

_main:
    ; définit les deux régions une fois ; elles restent définies pendant toute l'exécution
    SELECT_TEXTURE TEX_SHIP
    DEFINE_REGION REGION_PLAIN, 0,  0, 31, 31, 16, 16   ; moitié gauche de l'image
    DEFINE_REGION REGION_FLAME, 32, 0, 63, 31, 16, 16   ; moitié droite
    ...

    ; (la partie mise à jour est inchangée, mais les limites sont maintenant MIN_X 16 ... MAX_X 624, MIN_Y 16 ... MAX_Y 344)

    ; le moteur brûle tant que Up est maintenu : « maintenu » vaut 1 ou 0, soit le numéro de région
    in    R7, INP_GamepadUp
    igt   R7, 0                     ; R7 = 0 (REGION_PLAIN) ou 1 (REGION_FLAME)

    ; ---- dessin ----
    CLEAR COLOR_DARKBLUE
    SELECT_TEXTURE TEX_SHIP         ; (CLEAR ne la change pas ; gardé par souci de clarté)
    out   GPU_SelectedRegion, R7
    DRAW  R5, R6
```

Le programme complet se trouve dans [examples/hello/sprite.asm](examples/hello/sprite.asm). Compilez-le et lancez-le, en volant vers la droite puis vers le haut :

```sh
v32as --build-scripts -o obj/sprite.vbin sprite.asm && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=60 --screenshot-file=shot-%d.png --input='Right@10-30,Up@40-70' bin/sprite.v32 </dev/null
```

![le vaisseau, moteur allumé](images/hello-sprite.png)

Trois nouveautés :

**La directive `%texture`.** `%texture TEX_SHIP "assets/ship.png"` dit à `v32as` : « cette cartouche a une texture, appelée `TEX_SHIP`, faite à partir de ce PNG ». Trois conséquences :

1. L'assembleur ajoute la texture au XML qu'il écrit (voir plus bas).
2. `TEX_SHIP` devient une **constante contenant le numéro de la texture**. Les textures sont numérotées 0, 1, 2, ... dans l'ordre de leurs directives, donc `TEX_SHIP` vaut 0. Vous n'écrivez jamais le numéro ; vous utilisez le nom, ainsi le programme et la cartouche sont toujours d'accord.
3. Le script de compilation apprend que `assets/ship.png` doit être converti avec `png2vircon`.

**Définir une région.** Une texture est une grande image, et une cartouche peut y loger des centaines de sprites ; avant de dessiner, vous décrivez donc le rectangle que vous voulez. `DEFINE_REGION id, minx, miny, maxx, maxy, hotx, hoty` (une macro de `hw.inc`) écrit les sept ports du GPU qui s'en chargent, pour la texture *sélectionnée*. Vous pouvez les voir avec `-E -P` :

```text
    mov   R0, 0
    out   GPU_SelectedTexture, R0
    mov   R0, 0
    out   GPU_SelectedRegion, R0
    mov   R0, 0
    out   GPU_RegionMinX, R0
    ...
    mov   R0, 16
    out   GPU_RegionHotspotY, R0
```

La région 0 est le rectangle de (0, 0) à (31, 31) de la texture, en pixels de *texture*, **bornes incluses** (de 0 à 31, cela fait 32 pixels). La région 1 est la moitié droite. Le **point d'ancrage** (hotspot), (16, 16), est le point de la région qui est placé à la position de dessin : le milieu du sprite, donc `DRAW R5, R6` place le centre du vaisseau en (x, y) et les limites (16 à 624) gardent le sprite entier à l'écran. Les régions n'ont aucun contenu au démarrage de la cartouche ; *définissez donc toujours une région avant de la dessiner* ; elles restent définies jusqu'à ce que vous les modifiiez. Le [chapitre 8](08-graphics.fr.md#régions-et-points-dancrage) traite des régions et des points d'ancrage, et le point de vue du GPU se trouve dans [Textures et régions du GPU](../asmref.fr.md#textures-et-régions-du-gpu).

**Une astuce à remarquer.** `igt R7, 0` laisse 0 ou 1 dans `R7`, ce qui correspond exactement aux numéros des deux régions ; `out GPU_SelectedRegion, R7` choisit donc le vaisseau simple ou celui avec une flamme, selon que Up est maintenu ou non. Il n'y a aucun `if`. Repérer qu'une comparaison produit déjà le nombre voulu est typique de la programmation en assembleur.

### Les fichiers produits

```sh
v32as --build-scripts -o obj/sprite.vbin sprite.asm
cat obj/sprite.xml
```

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello, sprite" version="1.0" />
    <binary path="sprite.vbin" />
    <textures>
        <texture path="ship.vtex" />
    </textures>
    <sounds>
    </sounds>
</rom-definition>
```

Remarquez le chemin : **`ship.vtex`**, et non `assets/ship.png`. Le XML nomme le fichier *converti*, sans le dossier, et `packrom` le cherche **à côté du XML**. Le script comporte une nouvelle étape, entre l'assemblage et l'empaquetage, qui le produit (dans `obj/`, à côté du XML) :

```sh
"$PNG2VIRCON" assets/ship.png -o obj/ship.vtex || abort_build
```

(`png2vircon` lit le PNG et écrit le `.vtex` : un petit en-tête, puis un mot de couleur de 32 bits par pixel.) Lancez `./Make.sh` et la chaîne produit `bin/sprite.v32`. Le [chapitre 5](05-build-pipeline.fr.md#la-définition-de-rom-xml) donne toutes les règles sur les chemins.

## Et ensuite

Vous avez parcouru toute la boucle : écrire de l'assembleur avec des directives, assembler, convertir les ressources, écrire la définition, empaqueter, exécuter, d'abord à la main puis avec le script de compilation.

- Vous voulez le langage en bref : registres, mémoire, sauts, routines ? Chapitre [4](04-assembly-essentials.fr.md).
- Vous voulez comprendre chaque directive, le XML et le script de compilation ? Chapitre [5](05-build-pipeline.fr.md).
- Vous voulez commencer à faire un jeu ? Les chapitres [7](07-game-loop-and-timing.fr.md) à [10](10-sound.fr.md) enseignent les éléments, et le [11](11-tutorial-pong.fr.md) les assemble.

---

← [2. Installation](02-installing.fr.md) · [Index](README.fr.md) · [4. L'essentiel de l'assembleur](04-assembly-essentials.fr.md) →
