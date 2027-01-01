[English](16-advanced-features.md) | [Español](16-advanced-features.es.md) | **Français**

# 16. Fonctionnalités avancées

Les quinze premiers chapitres ont construit des jeux à partir d'un seul fichier source, d'une seule
cartouche et des instructions que connaît l'assembleur officiel. v32as sait faire davantage, et ce
chapitre fait le tour du reste : découper un programme en **fichiers objets** et les lier, demander à
l'assembleur d'être exactement aussi strict que l'officiel (**`--standard`**), le **code
auto-modifiant** qui réécrit ses propres instructions, l'**optimiseur** `v32opt` sur du code écrit à
la main, le **mélange** de votre assembleur avec ce qu'écrit un compilateur (v32cc, v32lua), les
**fichiers d'adresses** `-r` et `--symbols`, la construction d'un **BIOS** avec `-b`, le format
exécutable `--v32x` en quelques lignes, et enfin les **performances** : ce que coûte une
instruction, mesuré plutôt que deviné.

Rien de tout cela n'est nécessaire pour écrire un jeu, et vous vous servirez rarement de la plupart
de ces outils, mais chaque sujet comble un manque qui finit tôt ou tard par se présenter : le
programme devenu trop gros pour un seul fichier, la cartouche qui doit se compiler avec les outils
d'origine, la boucle trop lente. Il vous faut les chapitres [5](05-build-pipeline.fr.md) (la
compilation) et [6](06-preprocessor-and-macros.fr.md) (macros et `%include`), ainsi que
[15](15-debugging.fr.md) pour les sessions de débogage. Tous les programmes se trouvent dans
[`examples/ch16-advanced/`](examples/ch16-advanced/), un dossier par section. Tout a été exécuté avec
v32as et v32asld `20261229-dev`, v32opt `20270101-release` et v32sim `20270101-release` avec le StandardBios (`$BIOS`
est le chemin de son `StandardBios.v32`) ; la sortie que vous voyez est réelle, abrégée là où c'est
indiqué.

## Sommaire

- [Fichiers objets et éditeur de liens](#fichiers-objets-et-éditeur-de-liens)
- [Compatibilité stricte : --standard](#compatibilité-stricte----standard)
- [Code auto-modifiant](#code-auto-modifiant)
- [L'optimiseur](#loptimiseur)
- [Mélanger avec la sortie d'un compilateur](#mélanger-avec-la-sortie-dun-compilateur)
- [Fichiers d'adresses : -r et --symbols](#fichiers-dadresses---r-et---symbols)
- [Compilations de BIOS](#compilations-de-bios)
- [--v32x, en bref](#--v32x-en-bref)
- [Code machine : --hex](#code-machine----hex)
- [Performances](#performances)
- [Et ensuite](#et-ensuite)

## Fichiers objets et éditeur de liens

Jusqu'ici, `v32as` lisait **tout** le source (un fichier plus ses `%include`) et écrivait le
programme fini. Un **fichier objet** procède autrement : `v32as -C` assemble un fichier source en un
fichier `.v32ob` dont les adresses ne sont pas encore définitives, et `v32asld` réunit plusieurs
fichiers objets dans le VBIN. Ce que vous y gagnez : un fichier n'est réassemblé que s'il a changé,
deux fichiers peuvent employer les mêmes noms d'étiquettes *locales*, et un ensemble de routines
prêtes à l'emploi peut être conservé sous forme d'**archive**.

Deux directives indiquent ce qui franchit la frontière entre fichiers objets. `global _name` rend une
étiquette visible des autres fichiers objets, et `extern _name` signifie « cette étiquette est
définie dans un autre fichier objet ». Toute étiquette qui n'est **pas** `global` reste privée à son
propre fichier objet. C'est l'inverse du monde de `%include`, où tous les fichiers partagent un même
espace de noms.

L'exemple est [`examples/ch16-advanced/two-files/`](examples/ch16-advanced/two-files/) : un
programme principal et trois petits fichiers objets. Le programme principal nomme ce dont il a
besoin :

```asm
extern _draw_box                    ; défini dans box.asm : R0 = x, R1 = y, R2 = w, R3 = h, R4 = couleur
extern _show_number                 ; défini dans number.asm : R0 = x, R1 = y, R2 = valeur
global _main                        ; (pas obligatoire : l'éditeur de liens démarre de toute façon au premier mot)
```

`box.asm` et `number.asm` définissent chacun une routine `global` et **incluent leur propre copie**
des routines de bibliothèque qu'ils utilisent (`draw.asm` pour `_fill_rect`, `text.asm` pour
`_print_int`) ; `unused.asm` contient `_flash`, que personne n'appelle. L'assemblage se fait en une
commande par fichier ; `-MD -MP` écrivent en plus un fichier `.d` qui liste les inclusions de chacun,
pour `make` (chapitre [5](05-build-pipeline.fr.md)) :

```sh
$ v32as -C -MD -MP -o obj/main.v32ob main.asm
$ v32as -C -MD -MP -o obj/box.v32ob box.asm
$ v32as -C -MD -MP -o obj/number.v32ob number.asm
$ v32as -C -MD -MP -o obj/unused.v32ob unused.asm
$ ls obj
box.d
box.v32ob
main.d
main.v32ob
number.d
number.v32ob
unused.d
unused.v32ob
$ cat obj/box.d
obj/box.v32ob: \
  box.asm \
  ../../lib/hw.inc \
  ../../lib/draw.asm

../../lib/hw.inc:

../../lib/draw.asm:
```

Les trois fichiers objets de bibliothèque vont dans une **archive** avec `-A`, et le programme est
lié à partir du fichier objet principal et de l'archive. `--entry _main` indique où commence
l'exécution (nous y revenons dans un instant) et `-g` écrit les fichiers de débogage, comme au
chapitre [15](15-debugging.fr.md#fichiers-de-débogage---g) :

```sh
$ v32asld -A obj/libgfx.a obj/box.v32ob obj/number.v32ob obj/unused.v32ob
$ v32asld -g --entry _main -o obj/game.vbin obj/main.v32ob obj/libgfx.a
$ wc -c obj/game.vbin obj/game.vbin.sym
 812 obj/game.vbin
 825 obj/game.vbin.sym
1637 total
```

Un éditeur de liens ne prend dans une archive **que les membres qui définissent un symbole encore
manquant**. `unused.v32ob` ne définit rien dont le programme ait besoin, il n'est donc pas dans le
programme : son `_flash` n'est pas dans la table des symboles (`grep -c` compte 0 ligne), alors que
les routines utilisées y sont :

```sh
$ grep -c _flash obj/game.vbin.sym
0
$ grep -E '_(main|draw_box|fill_rect|show_number|print_int),' obj/game.vbin.sym
F,_main,0x20000000,37,main.asm,12
F,_draw_box,0x20000029,26,box.asm,11
F,_fill_rect,0x20000043,27,../../lib/draw.asm,14
F,_show_number,0x2000005E,5,number.asm,10
F,_print_int,0x20000079,22,../../lib/text.asm,43
```

Aucune exécution de `v32as` n'écrit la définition de ROM d'un programme *lié* : le XML destiné à
`packrom` est donc écrit à la main, dans le Makefile de l'exemple, qui effectue toutes les étapes
ci-dessus :

```sh
$ cat Makefile
# Makefile: a two-file project with a small archive, built with v32as -C and v32asld
# byproducts go to obj/, the cartridge to bin/ (v32as and v32asld create the folders)
V32AS    ?= v32as
V32ASLD  ?= v32asld

OBJS     := obj/main.v32ob
LIBOBJS  := obj/box.v32ob obj/number.v32ob obj/unused.v32ob

all: bin/game.v32

# every source becomes an object; -MD -MP also write obj/main.d etc: the files each one includes
obj/%.v32ob: %.asm
	$(V32AS) -C -MD -MP -o $@ $<

# the objects that other programs may want, bundled in an archive
obj/libgfx.a: $(LIBOBJS)
	$(V32ASLD) -A $@ $(LIBOBJS)

# link: the main program first, then the archive (only the members that are needed come in)
obj/game.vbin: $(OBJS) obj/libgfx.a
	$(V32ASLD) -g --entry _main -o $@ $(OBJS) obj/libgfx.a

# packrom wants a ROM definition; no v32as run writes one for a linked program, so write it here
obj/game.xml:
	mkdir -p obj
	printf '%s\n' '<?xml version="1.0" encoding="UTF-8" standalone="no" ?>' \
	  '<rom-definition version="1.0">' \
	  '    <rom type="cartridge" title="Ch16: two files" version="1.0" />' \
	  '    <binary path="game.vbin" />' \
	  '    <textures>' '    </textures>' '    <sounds>' '    </sounds>' \
	  '</rom-definition>' > $@

bin/game.v32: obj/game.xml obj/game.vbin
	mkdir -p bin
	packrom obj/game.xml -o $@

clean:
	rm -rf bin obj

-include $(wildcard obj/*.d)
```

`make` saute ce que les commandes ci-dessus ont déjà construit et fait le reste (le XML et la
cartouche) ; ensuite, la cartouche tourne comme n'importe quelle autre :

```sh
$ make
mkdir -p obj
printf '%s\n' '<?xml version="1.0" encoding="UTF-8" standalone="no" ?>' \
  '<rom-definition version="1.0">' \
  '    <rom type="cartridge" title="Ch16: two files" version="1.0" />' \
  '    <binary path="game.vbin" />' \
  '    <textures>' '    </textures>' '    <sounds>' '    </sounds>' \
  '</rom-definition>' > obj/game.xml
mkdir -p bin
packrom obj/game.xml -o bin/game.v32
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --screenshot-at=30 --screenshot-file=obj/two-%d.png bin/game.v32 </dev/null
[screenshot] frame 30: wrote obj/two-30.png
```

![Deux boîtes encadrées et le nombre 42, à partir de deux fichiers objets et d'une archive](images/ch16-two-files.png)

### Point d'entrée et ordre de liaison

« Les fichiers objets sont placés dans l'ordre de la ligne de commande ; le premier mot du premier
fichier objet est le point d'entrée » : l'éditeur de liens ne cherche pas `_main`. Un programme lié
avec un autre fichier objet placé devant le principal commence par exécuter *la première instruction
de ce fichier objet*, sans rien dire :

```sh
$ v32asld -o obj/first.vbin obj/box.v32ob obj/number.v32ob obj/main.v32ob; echo "exit status $?"
exit status 0
$ od -A d -t x4 -j 12 -N 8 obj/first.vbin
0000012 54000000 54200000
0000020
```

Le premier mot est `0x54000000`, un `push R0` : la première instruction de `_draw_box`, que personne
n'a appelée. Le chapitre [15](15-debugging.fr.md#erreurs-cpu) présente les erreurs CPU qui découlent
d'une entrée au milieu d'une routine. `--entry` y remédie : à moins que le symbole ne soit déjà le
premier mot, l'éditeur de liens place un `jmp _main` de deux mots devant le premier fichier objet (le
mot `0x0A000000` et l'adresse qui le suit) :

```sh
$ v32asld --entry _main -o obj/entry.vbin obj/box.v32ob obj/number.v32ob obj/main.v32ob; echo "exit status $?"
exit status 0
$ od -A d -t x4 -j 12 -N 8 obj/entry.vbin
0000012 0a000000 200000a1
0000020
$ v32asld --entry _nothing -o obj/bad.vbin obj/main.v32ob obj/libgfx.a; echo "exit status $?"
v32asld: error: entry symbol '_nothing' is not defined by any object
exit status 1
```

Les archives sont parcourues **après** tous les fichiers objets, quelle que soit leur place sur la
ligne de commande, et `-L DIR -l NAME` trouve `NAME.v32a` ou `libNAME.a` dans `DIR` et le traite de
la même manière :

```sh
$ v32asld -g -L obj -l gfx --entry _main -o obj/viaL.vbin obj/main.v32ob; cmp obj/viaL.vbin obj/game.vbin && echo "same program"
same program
```

### Ce dont se plaint l'éditeur de liens

Deux erreurs que vous rencontrerez : un symbole que personne ne définit, et un symbole défini deux
fois :

```sh
$ v32asld -o obj/bad.vbin obj/main.v32ob; echo "exit status $?"
v32asld: error: undefined reference to `_draw_box' (first used in obj/main.v32ob)
v32asld: error: undefined reference to `_show_number' (first used in obj/main.v32ob)
exit status 1
$ v32asld -o obj/bad.vbin obj/main.v32ob obj/box.v32ob obj/box.v32ob obj/number.v32ob; echo "exit status $?"
v32asld: error: '_draw_box' is defined in both obj/box.v32ob and obj/box.v32ob
exit status 1
```

La seconde erreur exige le même fichier objet cité deux fois. Un fichier objet qui est aussi membre
d'une archive ne crée pas de conflit : l'archive est parcourue après tous les fichiers objets et ne
fournit que ce qui reste indéfini, si bien qu'un membre que vous avez vous-même cité n'est pas
importé une seconde fois (les versions antérieures de `v32asld`, avant `20261128-dev`, signalaient
dans ce cas `'_draw_box' is defined in both box.v32ob and libgfx.a(box.v32ob)`) :

```sh
$ v32asld --entry _main -o obj/both.vbin obj/main.v32ob obj/box.v32ob obj/number.v32ob obj/libgfx.a; echo "exit status $?"
exit status 0
```

Un `extern` qu'aucun code n'utilise n'est qu'un avertissement (`-w` le fait taire). Et comme seules
les étiquettes `global` sont partagées, deux fichiers objets peuvent avoir chacun un `_helper` :
[`two-files/local/`](examples/ch16-advanced/two-files/local/) contient `a.asm` et `b.asm`, chacun avec
un `_helper` privé, et ils se lient sans conflit (la table des symboles montre les deux) :

```sh
$ v32as -C -o obj/a.v32ob a.asm && v32as -C -o obj/b.v32ob b.asm
$ v32asld -g -o obj/ab.vbin obj/b.v32ob obj/a.v32ob && cat obj/ab.vbin.sym
# v32as symbols v1: kind,name,address,words,cfile,cline
F,_main,0x20000000,5,b.asm,5
F,_helper,0x20000005,3,b.asm,10
F,_a,0x20000008,3,a.asm,5
F,_helper,0x2000000B,3,a.asm,9
```

> [!NOTE]
> Voilà pourquoi `-C` et `%include` font bon ménage : `box.asm` inclut `draw.asm` à sa **fin**, et la
> copie de `_fill_rect` qui l'accompagne est privée au fichier objet. Un programme qui lie
> `box.v32ob` et un fichier objet doté de son propre `_fill_rect` contient deux routines de ce nom, et
> chaque fichier objet appelle la sienne.

### Réunir des fichiers objets : -R

`v32asld -R` ne produit pas de programme : il réunit des fichiers objets en **un seul fichier objet**
qui conserve ses relocations et ses `extern`, de sorte qu'un groupe de fichiers peut être transmis,
puis lié plus tard, comme un tout :

```sh
$ v32asld -R -o obj/gfx.v32ob obj/box.v32ob obj/number.v32ob; echo "exit status $?"
exit status 0
$ v32asld -g --entry _main -o obj/joined.vbin obj/gfx.v32ob obj/main.v32ob; echo "exit status $?"
exit status 0
```

Une exécution avec `-R` n'accepte aucune des options `-b`, `-c`, `-O`, `-g`, `-r`, `--symbols` ni
`--entry` : il n'y a pas encore d'adresses définitives.

## Compatibilité stricte : --standard

v32as est un sur-ensemble de l'assembleur officiel : tout ce qu'accepte `assemble`, il l'accepte, en
produisant les mêmes octets. `--standard` supprime les extensions, ce qui vous permet de vous
demander « l'outil officiel accepterait-il ceci ? » sans l'avoir sous la main, ou d'écrire des
cartouches qui doivent se compiler avec les outils d'origine. Les principales différences :

| Domaine | Dans v32as | Avec `--standard` |
|---|---|---|
| Nombres | `0b1010`, `2Ah`, `#42` ; un zéro initial signifie **octal** | tous des erreurs ; un zéro initial reste décimal |
| Registres | `IP`, `IR`, `IV` sont acceptés dans `mov` | n'existent pas |
| Opérandes | `_table+2` (une étiquette et une constante) | une erreur |
| Préprocesseur | `%if`, `%assign`, `%eval`, `%rep`, macros de type fonction, `%macro` et étiquettes `.local` | seulement `%define`, `%undef`, `%ifdef`, `%ifndef`, `%else`, `%endif`, `%include`, `%error`, `%warning` |
| `%include` | `<file>`, répertoires `-I` | `"file"`, uniquement à côté du fichier qui inclut |
| `datafile` | le chemin de recherche des inclusions | le chemin tel qu'écrit, depuis le dossier courant (et à côté du source) |
| Données | `zstring` | non disponible |
| Ligne de commande | plusieurs fichiers d'entrée | un seul |

(Le README de v32as donne la liste complète.)
[`standard/standard.asm`](examples/ch16-advanced/standard/standard.asm) est écrit dans le dialecte
officiel : `%define` avec des valeurs simples, pas de macros, pas d'étiquettes locales, pas de
`label+N`. Il doit donner les mêmes octets de trois manières différentes, ce que vérifie `cmp` :

```sh
$ v32as --standard -o obj/std.vbin standard.asm
$ v32as -o obj/ext.vbin standard.asm
$ assemble standard.asm -o obj/official.vbin
$ cmp obj/std.vbin obj/official.vbin && cmp obj/ext.vbin obj/official.vbin && echo "all three files are identical"
all three files are identical
$ wc -c obj/official.vbin
448 obj/official.vbin
```

(L'`assemble` utilisé ici est l'outil officiel de la version `v26.11.05` des DevTools ; il n'affiche rien quand il
réussit.)

### Le piège de l'octal

Le seul cas où les deux assembleurs **divergent sur un programme qu'ils acceptent tous deux** est un
nombre avec un zéro initial. v32as lit `010` comme de l'octal (8), comme le font le C et bien des
assembleurs ; l'assembleur officiel le lit en décimal (10).
[`octal.asm`](examples/ch16-advanced/standard/octal.asm) contient `010`, `0777` et `10` :

```sh
$ v32as -o obj/octal.vbin octal.asm
octal.asm:3:15: warning: '010' is octal here, but the official assembler reads it as decimal (use --standard for that, or drop the leading zero)
octal.asm:4:15: warning: '0777' is octal here, but the official assembler reads it as decimal (use --standard for that, or drop the leading zero)
$ v32as -T octal.asm 2>/dev/null | grep immediate
immediate:   0x00000008
immediate:   0x000001FF
immediate:   0x0000000A
$ v32as --standard -T octal.asm | grep immediate
immediate:   0x0000000A
immediate:   0x00000309
immediate:   0x0000000A
$ assemble octal.asm -o obj/octal-official.vbin && v32as --standard -o obj/octal-std.vbin octal.asm && cmp obj/octal-official.vbin obj/octal-std.vbin && echo "--standard = the official assembler"
--standard = the official assembler
```

La première commande avertit pour chaque littéral, ce qui est tout l'intérêt de l'avertissement. Les
deux listes d'immédiats diffèrent (`0x00000008` contre `0x0000000A`, `0x000001FF` contre
`0x00000309`). Une cartouche écrite avec `0100` pour dire « cent » se compile sans erreur, avec la
mauvaise valeur, et rien d'autre ne le signale.

> [!WARNING]
> N'écrivez pas de zéros initiaux. `100`, `0x64` et `0100` se ressemblent et valent 100, 100 et 64.
> Si vous devez conserver un programme qui en contient, compilez-le aussi avec `--standard` et
> comparez les octets.

### Ce que refuse `--standard`

[`extras.asm`](examples/ch16-advanced/standard/extras.asm) utilise cinq extensions, une par ligne.
v32as les accepte telles quelles ; `--standard` signale chacune d'elles, et l'outil officiel
s'arrête à la première en en disant moins :

```sh
$ v32as -o obj/extras.vbin extras.asm; echo "exit status $?"
exit status 0
$ v32as --standard -o obj/extras.vbin extras.asm; echo "exit status $?"
extras.asm:3:15: error: binary literals ('0b1010') are not supported by the official assembler (--standard)
extras.asm:4:15: error: bad number '2Ah'
extras.asm:5:15: error: unexpected character '#'
extras.asm:6:15: error: 'label +/- integer' is not part of the official assembler's language
extras.asm:7:15: error: unknown identifier 'IP'
exit status 1
$ assemble extras.asm -o obj/extras-official.vbin; echo "exit status $?"
extras.asm:3: lexer error: bad floating point literal
assemble: error: assembly terminated
exit status 1
```

Servez-vous de `--standard` comme d'une vérification, par exemple dans les tests d'un projet destiné
à se compiler avec les outils d'origine. Pour la compilation d'un jeu ordinaire, il ne fait que vous
priver des macros.

## Code auto-modifiant

Une instruction Vircon32 occupe un ou deux mots de 32 bits en mémoire, et la RAM est inscriptible.
Un programme qui s'exécute **depuis la RAM** peut donc écraser une instruction pas encore exécutée,
pour remplacer une opération ou une constante par quelque chose de calculé. v32as dispose de trois
registres internes pour cela ([asmref](../asmref.fr.md#registres-internes-dans-v32as-extension)) :

| Instruction | Effet |
|---|---|
| `mov Rn, IP` | charge l'adresse de l'instruction suivante : *où suis-je en train de m'exécuter ?* |
| `mov IR, Rn` | **remplace le mot de l'instruction suivante** par `Rn` |
| `mov IV, Rn` | **remplace l'immédiat** de l'instruction suivante par `Rn` |

`IR` et `IV` ne sont pas des registres : chacun est une écriture en mémoire dont v32as remplit
l'adresse, celle du mot à modifier ; ainsi `mov IV, R1` suivi de `mov R0, 0` transforme le `0` en ce
que contient `R1`. C'est une astuce réservée au code qui ne peut fonctionner *qu'en* RAM ; dans la
cartouche, l'écriture tombe sur la ROM et échoue.

[`selfpatch/walk.asm`](examples/ch16-advanced/selfpatch/walk.asm) est un module de routines de ce
genre. `_walk` ajoute ou soustrait un pas, l'instruction étant choisie par l'appelant :

```asm
_walk:
    mov   IR, R2                    ; écraser le MOT de l'instruction suivante avec R2 ...
    iadd  R0, R1                    ; ... celle-ci devient donc ce que dit R2 : iadd ou isub
    ret
```

et `_paint` modifie l'immédiat d'un `mov` :

```asm
_paint:
    push  R0
    mov   IV, R1                    ; écraser l'IMMÉDIAT de l'instruction suivante avec R1
    mov   R0, 0                     ; ... ce 0 devient la couleur
    out   GPU_MultiplyColor, R0
    pop   R0
    ret
```

Le listing montre ce que v32as en a fait (`-O 0x2000` donne les adresses, puisque le module est
assemblé pour l'adresse en RAM où il s'exécute) :

```sh
$ v32as -O 0x2000 -T walk.asm | grep -A3 -E 'OFFSET: +0x0000(2008|200A|2015|2017)'
OFFSET:      0x00002008
instruction: 0x4E054000
immediate:   0x0000200A
-----------------------
OFFSET:      0x0000200A
instruction: 0x98020000
-----------------------
OFFSET:      0x0000200B
--
OFFSET:      0x00002015
instruction: 0x4E034000
immediate:   0x00002018
-----------------------
OFFSET:      0x00002017
instruction: 0x4E000000
immediate:   0x00000000
-----------------------
```

À `0x2008`, le `mov IR, R2` est un `mov` vers l'adresse mémoire `0x0000200A`, où se trouve le
`iadd R0, R1` (une instruction d'un mot, `0x98020000`). À `0x2015`, le `mov IV, R1` écrit à
`0x00002018` : le second mot du `mov R0, 0` situé à `0x2017`.

Comme il doit s'exécuter depuis la RAM, le module est **assemblé pour la RAM**, dans une étape à
part, et la cartouche en transporte une copie qu'elle déplace en RAM au démarrage. `-O 0x2000`
assemble pour cette adresse, et `datafile` intègre le binaire à la cartouche
([`selfpatch.asm`](examples/ch16-advanced/selfpatch/selfpatch.asm)) :

```asm
    mov   SR, _image+3              ; l'en-tête VBIN fait 3 mots : le sauter
    mov   DR, CODE_BASE             ; 0x2000
    mov   CR, [_image+2]            ; la longueur du programme, lue dans l'en-tête
    movs                            ; le copier en RAM
...
; le module, tel que construit par `v32as -O 0x2000 -o walk.bin walk.asm`
_image:
    datafile "walk.bin"
```

(`walk.bin` est conservé dans le dossier pour que l'exemple se compile en une seule commande ; le
Makefile le reconstruit quand `walk.asm` change.)

```sh
$ make
v32as -g --build-scripts -o obj/selfpatch.vbin selfpatch.asm
./Make.sh

Optimize the ASM code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r -x --max-frames=300 --screenshot-at=40 --screenshot-file=obj/sp-%d.png bin/selfpatch.v32 </dev/null
[screenshot] frame 40: wrote obj/sp-40.png
```

![Le carré déplacé par le module en RAM, et l'adresse indiquée par le module](images/ch16-selfpatch.png)

Le texte du haut est la réponse de `_where`, `mov R0, IP` : le programme, qui s'exécute depuis la
RAM, indique `8222` = `0x201E`, une adresse en RAM et non dans la page de la cartouche `0x20000000`.
Dans v32sim, la modification est visible :
[`sessions/patched.cmd`](examples/ch16-advanced/selfpatch/sessions/patched.cmd) s'arrête une fois
dans une trame pendant que le carré va vers la droite, puis de nouveau après son demi-tour, et lit
chaque fois le mot à `0x200A` :

```sh
$ cat sessions/patched.cmd
# _walk rewrites the word at 0x200A (its `iadd R0, R1`) before every use: look at it going right, then going left
break _draw
continue
x/D 0x0000200A 1
unbreak 0
watch 0x00000001 = 1
continue
tbreak _draw
continue
tbreak _draw
continue
x/D 0x0000200A 1
quit
$ v32sim -B $BIOS --fast -q --source bin/selfpatch.v32 < sessions/patched.cmd
[breakpoint] triggered on 0x20000037 (selfpatch.asm:62 in _draw)
0x0000200A/D: IADD R0, R1
Watchpoint set: [0x00000001] == 0x00000001
[wpoint] triggered: [0x00000001] == 0x00000001 (current: 0x00000001 vs 0x00000001)
[tbreak] triggered on 0x20000037 (selfpatch.asm:62 in _draw)
[tbreak] triggered on 0x20000037 (selfpatch.asm:62 in _draw)
0x0000200A/D: ISUB R0, R1
```

### Laissé dans la cartouche

Si le module reste dans la ROM, le premier `mov IR` écrit dans une mémoire en lecture seule.
[`selfpatch-rom.asm`](examples/ch16-advanced/selfpatch/selfpatch-rom.asm) inclut `walk.asm` par
`%include` dans la cartouche. v32as voit le problème venir et avertit aux deux lignes de
modification, et l'exécution se termine par une erreur CPU, numéro 1, `InvalidMemoryWrite`
(chapitre [15](15-debugging.fr.md#erreurs-cpu)) :

```sh
$ v32as -g --rom-xml obj/sp-rom.xml -o obj/sp-rom.vbin selfpatch-rom.asm
walk.asm:18:5: warning: IR is patched at run time: this code must execute from RAM, cartridge ROM is read-only
walk.asm:35:5: warning: IV is patched at run time: this code must execute from RAM, cartridge ROM is read-only
$ packrom obj/sp-rom.xml -o bin/sp-rom.v32
$ v32sim -B $BIOS --fast -q -r -x --max-frames=400 bin/sp-rom.v32 </dev/null; echo "exit status $?"
[v32sim] system error 1 at IP=0x20000015
exit status 3
```

> [!CAUTION]
> Le code auto-modifiant est difficile à déboguer, difficile à lire, et **dangereux pour
> l'optimiseur** : `v32opt` ne connaît pas `IR` et `IV`, il ne sait donc pas que l'instruction
> suivante va changer. Gardez ce code dans un petit module, commentez chaque modification, et
> tenez-le à l'écart de ce qui passe par `v32opt`. Sur cette console, cela en vaut rarement la peine :
> une table de sauts ou quelques routines générées par `%rep` vous donnent la vitesse sans aucun
> risque.

## L'optimiseur

`v32opt` réécrit un fichier en langage d'assemblage en un fichier plus rapide. Le `Make.sh` généré
le lance par défaut et empaquette le résultat dans une seconde cartouche, `NAMEOpt.v32`, à côté de
la cartouche normale ([chapitre 5](05-build-pipeline.fr.md)). Il a été écrit pour la **sortie des
compilateurs** : sur du code écrit à la main, il fait ce qu'il sait reconnaître.

[`optimize/checksum.asm`](examples/ch16-advanced/optimize/checksum.asm) remplit un tableau et en fait
la somme, comme on l'écrit la première fois, puis affiche la somme de contrôle et les **cycles CPU
qu'ont pris les deux routines** (lus dans `TIM_CycleCounter` avant et après). La compilation Opt est
produite par le script généré :

```sh
$ v32as -g --build-scripts -o obj/checksum.vbin checksum.asm
$ ./Make.sh | tail -n 3
--------------------------

BUILD SUCCESSFUL
$ ls bin
checksum.v32
checksumOpt.v32
```

Chaque cartouche conserve ses deux résultats en RAM, pour qu'une commande puisse les lire
(`--dump=2@0` : deux mots à partir de l'adresse 0) :

```sh
$ for c in checksum checksumOpt; do echo -n "$c: "; v32sim -B $BIOS --fast -q -r --max-frames=300 --dump=2@0 bin/$c.v32 </dev/null | tr '\n' ' '; echo; done
checksum: 6048 1097
checksumOpt: 6048 1096
```

La somme est la même (6048) ; les cycles sont passés de 1097 à 1096 : **un seul**. L'optimiseur a
trouvé le `mov R0, 0` en double que j'avais laissé dans `_checksum` (« une habitude : le remettre à
zéro par précaution ») et l'a supprimé. La différence entre l'assembleur qu'on lui a donné et ce
qu'il a produit raconte toute l'histoire :

```sh
$ diff obj/checksumPre.asm obj/checksumOpt.asm
53d52
<
80,81d78
<
< ; _fill: array[i] = 3 * i for i = 0 .. N-1. Clobbers R1 to R4.
100d96
<     mov   R0, 0                         ; (a habit: set it again to be safe)
142a139
> __v32opt_loop_1:
148c145,146
<     jmp   _print_string_loop
---
>     mov   R3, [R2]                      ; the next character
>     JT R3, __v32opt_loop_1
211a210
> __v32opt_loop_2:
214c213,214
<     jmp   _print_centered_count
---
>     mov   R2, [R3]
>     JT R2, __v32opt_loop_2
```

Outre la ligne supprimée, le diff montre des boucles de la *bibliothèque*, `_print_string` et
`_print_centered`, retournées (une boucle dont le test est en bas économise un `jmp` par tour), ce
qui n'a pas d'importance ici puisqu'elles ne s'exécutent qu'une fois. `v32opt -t` liste les
transformations appliquées :

```sh
$ v32opt -O3 -t obj/checksumPre.asm | tr '\n' ' '
peephole-jumps:2 peephole-movs:1 loop-invert:2 total:5
```

### Écrire pour l'optimiseur

Les grandes passes de l'optimiseur (promotion des variables locales en registres, déroulage,
suppression des cadres) recherchent les **formes produites par le compilateur** : une fonction
`__function_NAME` avec `push BP` / `mov BP, SP`, des variables locales à `[BP-1]` et en dessous, des
étiquettes de boucle `.local`. [`optimize/frames.asm`](examples/ch16-advanced/optimize/frames.asm) est
le même programme écrit de cette façon, à la main. Il commence comme un programme compilé, par un
`call __function_main` *sans étiquette* et un `hlt` (les racines à partir desquelles l'optimiseur
lance sa recherche du code vivant) :

```asm
    call  __function_main
    hlt

__function_main:
    in    R5, TIM_CycleCounter
    call  __function_fill
    call  __function_checksum
```

```sh
$ v32as -g --build-scripts -o obj/frames.vbin frames.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ for c in frames framesOpt; do echo -n "$c: "; v32sim -B $BIOS --fast -q -r --max-frames=300 --dump=2@0 bin/$c.v32 </dev/null | tr '\n' ' '; echo; done
frames: 6048 1948
framesOpt: 6048 788
$ v32opt -O3 -t obj/framesPre.asm | tr '\n' ' '
peephole-dead-stores:1 peephole-forwarding:5 peephole-immediate-prop:1 peephole-jumps:1 peephole-movs:1 peephole-dead-regs:4 peephole-copies:18 omit-frame-pointers:2 promote-regs:15 loop-invert:5 loop-index:1 loop-unroll-partial:1 loop-strength:1 total:56
```

1948 cycles sont devenus 788 (60 % de moins, pour le même résultat) : les variables locales vivent
dans des registres, les cadres ont disparu, les boucles sont retournées et déroulées. Comparez avec
les 5 transformations et l'unique cycle obtenus plus haut pour le même travail écrit de façon
« naturelle » : l'optimiseur n'a rien de magique, c'est un outil de reconnaissance de motifs, et
`frames.asm` est écrit sous la forme qu'il connaît. La section suivante montre la même chose sur la
sortie même du compilateur.

### Ce que v32opt fait au C

[`optimize/ck.c`](examples/ch16-advanced/optimize/ck.c) effectue le même travail en C. Trois
compilations permettent de comparer ce que peut faire l'optimiseur, produites par le
[Makefile](examples/ch16-advanced/optimize/Makefile) : sans `v32opt`, avec `v32opt -O3` sur
l'assembleur du compilateur lui-même, et avec `-O3` sur l'assembleur *prétraité*
(`v32as -E -P --keep-locals`), qui est ce que le `Make.sh` généré lui fournit pour chaque programme :

```sh
$ make
mkdir -p obj
v32cc -g --no-build-scripts --rom-xml obj/ck.xml -o obj/ck.asm ck.c
v32as -w obj/ck.asm -o obj/ck.vbin
mkdir -p bin
packrom obj/ck.xml -o bin/ck.v32
v32opt -O3 obj/ck.asm -o obj/ckOpt.asm
v32as -w obj/ckOpt.asm -o obj/ckOpt.vbin
sed 's/ck.vbin/ckOpt.vbin/' obj/ck.xml > obj/ckOpt.xml
mkdir -p bin
packrom obj/ckOpt.xml -o bin/ckOpt.v32
v32as -E -P --keep-locals obj/ck.asm -o obj/ckPre.asm
v32opt -O3 obj/ckPre.asm -o obj/ckPreOpt.asm
v32as -w obj/ckPreOpt.asm -o obj/ckPreOpt.vbin
sed 's/ck.vbin/ckPreOpt.vbin/' obj/ck.xml > obj/ckPreOpt.xml
mkdir -p bin
packrom obj/ckPreOpt.xml -o bin/ckPreOpt.v32
$ for c in ck ckOpt ckPreOpt; do echo -n "$c: "; v32sim -B $BIOS --fast -q -r -x --max-frames=400 --frame-stats=obj/$c.csv --frame-stats-skip=260 --frame-stats-top=0 bin/$c.v32 </dev/null 2>&1 | grep 'cpu.cycles' | cut -c1-60; done
ck: [frame-stats] cpu.cycles             1956.00    1956    1956
ckOpt: [frame-stats] cpu.cycles              790.00     790     790
ckPreOpt: [frame-stats] cpu.cycles              790.00     790     790
$ for f in ckPre ck; do echo -n "$f.asm: "; v32opt -O3 -t obj/$f.asm | tr '\n' ' '; echo; done
ckPre.asm: peephole-dead-stores:1 peephole-forwarding:5 peephole-immediate-prop:1 peephole-movs:1 peephole-dead-regs:4 peephole-copies:18 dce:1 omit-frame-pointers:2 inline:1 promote-regs:15 loop-invert:3 loop-index:1 loop-unroll-partial:1 loop-strength:1 total:55
ck.asm: peephole-dead-stores:1 peephole-forwarding:5 peephole-immediate-prop:1 peephole-movs:1 peephole-dead-regs:4 peephole-copies:18 dce:1 omit-frame-pointers:2 inline:1 promote-regs:15 loop-invert:3 loop-index:1 loop-unroll-partial:1 loop-strength:1 total:55
```

Une trame coûte 1956 cycles sans l'optimiseur, et **790** avec, sur le texte du compilateur comme
sur le texte prétraité : les mêmes 55 transformations. Il n'en a pas toujours été ainsi. Le
préprocesseur renomme une `.label` locale au fichier en `function__label` (`.for_6_start` sous
`__function_checksum:` devient `__function_checksum__for_6_start`), et `v32opt` prend toute étiquette
commençant par `__function_` pour l'entrée d'une fonction : chaque boucle devenait donc une fonction
à part entière, et les passes de déroulage, de promotion et d'intégration en ligne ne trouvaient
rien (1951 cycles, 7 transformations, avec le `-E -P` de l'époque). `v32as -E --keep-locals`, nouveau
dans `20261128-dev`, laisse les `.labels` tels qu'ils sont écrits ; le `Make.sh` et le `Make.bat`
générés utilisent `v32as -E -P --keep-locals` pour la compilation Opt, si bien qu'un programme
compilé avec eux obtient le résultat du compilateur. Si vous lancez `v32as -E -P` à la main pour
alimenter `v32opt`, ajoutez `--keep-locals` ; l'autre effet de `-E` sur le texte (les `%define` de
nombres deviennent des nombres) n'a pas d'importance, car `v32opt` résout lui-même les `%define`
entiers.

### Deux pièges

**Du code mort qui ne l'était pas (corrigé dans `20261128-dev`).** La suppression du code mort
conserve ce qui est atteignable depuis l'entrée du programme et retire les routines
`__function_NAME` que rien n'atteint. Les anciennes versions de `v32opt` n'examinaient que le code
sans étiquette au début du fichier et `__function_main` : si vous donniez à votre programme une
entrée étiquetée (`_start:`, `_main:`) et appeliez vos routines à partir de là, elles n'étaient pas
atteintes, étaient **supprimées**, et la cartouche Opt appelait du code qui n'existait plus. Le
`v32opt` actuel examine chaque morceau de code tel qu'il est écrit, étiqueté ou non. Pour le
constater, voici `frames.asm` avec son entrée nommée `_main` et le début sans étiquette étiqueté
`_start` (le `sed` fait la copie), compilé avec le script généré ; les deux cartouches donnent la
même réponse, et aucune routine n'est perdue :

```sh
$ sed -e 's/^    call  __function_main/_start:\n    call  __function_main/' -e 's/^__function_main:/_main:/' -e 's/call  __function_main/call  _main/' frames.asm > trap.asm
$ v32as --build-scripts -o obj/trap.vbin trap.asm && ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ for c in trap trapOpt; do echo -n "$c: "; v32sim -B $BIOS --fast -q -r --max-frames=300 --dump=2@0 bin/$c.v32 </dev/null | tr '\n' ' '; echo; done
trap: 6048 1948
trapOpt: 6048 788
$ grep -c '^__function_' obj/trapPre.asm obj/trapOpt.asm
obj/trapPre.asm:2
obj/trapOpt.asm:2
$ rm trap.asm
```

(`v32opt -t` sur ce même fichier n'indique plus `dce:6`, comme c'était le cas
avec `v32opt` `20270101-release`, où `__function_fill` et `__function_checksum` avaient disparu de
`trapOpt.asm`.) Si vous avez un `v32opt` plus ancien, nommez votre entrée `__function_main` ou
laissez-la sans étiquette. Dans tous les cas, quand vous utilisez `v32opt` sur de l'assembleur écrit
à la main, **lancez la cartouche Opt** et comparez-la à la cartouche normale (comme avec la somme de
contrôle ci-dessus) avant de vous y fier. Le second piège est celui de la section précédente : le
code qui se modifie lui-même.

> [!TIP]
> Considérez l'optimiseur comme un second avis, pas comme une étape de confiance : compilez avec et
> sans, lancez les deux, comparez les nombres du programme (une somme de contrôle, le nombre de
> trames). `NO_OPT=1 ./Make.sh` ne compile que la cartouche normale, et `V32OPT_FLAGS=-O1 ./Make.sh`
> choisit un niveau plus prudent.

## Mélanger avec la sortie d'un compilateur

Les compilateurs v32cc (C) et v32lua (Lua) écrivent un langage d'assemblage que v32as sait lire, et
l'assembleur que vous écrivez peut être lié avec. Les deux côtés doivent s'accorder sur la
**convention d'appel** ([asmref](../asmref.fr.md#convention-dappel)) ; en bref :

- Les arguments sont sur la pile : l'appelant réserve de la place (`isub SP, N`), range l'argument
  *i* à `[SP+i]` et appelle ; l'appelé, après `push BP` / `mov BP, SP`, trouve l'argument *i* à
  `[BP+2+i]`.
- Le résultat revient dans `R0`.
- **Aucun registre ne survit à un appel** : c'est l'appelant qui sauvegarde ce dont il a encore
  besoin. Une routine appelée depuis le C n'a rien à préserver, mais une routine qui appelle du C ne
  doit pas s'attendre à retrouver ses registres.
- L'appelant libère l'espace des arguments après l'appel.
- Les compilateurs nomment une fonction C `NAME` avec l'étiquette `__function_NAME`.

L'exemple [`mixed/`](examples/ch16-advanced/mixed/) est une cartouche faite des deux. `mixed.c`
contient `main` et `wave` et appelle `bar_height`, écrite en assembleur
([`bars.asm`](examples/ch16-advanced/mixed/bars.asm)) ; `bar_height` rappelle `wave` en C, puis une
fonction en assembleur, `clamp`. Un extrait de `bars.asm` :

```asm
global __function_clamp
global __function_bar_height
extern __function_wave                ; écrite en C

; int bar_height( int i ) = clamp( wave( i * 10 ), 20, 180 )
__function_bar_height:
    push  BP
    mov   BP, SP
    isub  SP, 1                     ; place pour l'unique argument de wave()
    mov   R0, [BP+2]                ; i
    imul  R0, 10
    mov   [SP], R0
    call  __function_wave           ; une fonction écrite en C
    iadd  SP, 1                     ; l'appelant libère l'espace des arguments
```

`v32cc --asm-objects` écrit les lignes `global` et `extern` de ses fonctions, pour que son
assembleur puisse lui aussi être assemblé avec `-C` ; `-g` ajoute les marqueurs `;@src FILE:LINE`,
qui indiquent de quelle ligne de C provient chaque instruction, et `--map` dit à `v32as` de les
utiliser. Le Makefile :

```sh
$ make
mkdir -p obj
v32cc -g --no-build-scripts --asm-objects --rom-xml obj/mixed.xml -o obj/mixed.asm mixed.c
v32as -C --map obj/mixed.asm.debug obj/mixed.asm -o obj/mixed.v32ob
v32as -C bars.asm -o obj/bars.v32ob
v32asld -g -o obj/mixed.vbin obj/mixed.v32ob obj/bars.v32ob
mkdir -p bin
packrom obj/mixed.xml -o bin/mixed.v32
```

Les marqueurs figurent dans le texte écrit par le compilateur :

```sh
$ grep -n -A7 '^__function_wave:' obj/mixed.asm
1213:__function_wave:
1214-;@src mixed.c:15
1215-  push BP
1216-  mov BP, SP
1217-  isub SP, 1
1218-;@var n loc=BP+2 type=int
1219-;@var m loc=BP-1 type=int
1220-;@src mixed.c:17
```

Le fichier de débogage du programme fini (le `-g` de l'éditeur de liens) nomme les lignes des
**deux** langages : les lignes de C grâce à la table de correspondance, les lignes d'assembleur
telles quelles :

```sh
$ grep -m2 'mixed.c' obj/mixed.vbin.debug; grep -m2 'bars.asm' obj/mixed.vbin.debug
0x200003E5,mixed.c,15,wave
0x200003E9,mixed.c,17
0x20000461,bars.asm,14,__function_clamp
0x20000462,bars.asm,15
```

Une session v32sim voit donc au travers de la frontière entre langages.
[`sessions/bt.cmd`](examples/ch16-advanced/mixed/sessions/bt.cmd) s'arrête dans le `clamp` en
assembleur et demande une trace de la pile d'appels : elle montre la fonction en assembleur, la
fonction en assembleur qui l'a appelée, et la fonction C qui a appelé cette dernière :

```sh
$ v32sim -B $BIOS --fast -q --source bin/mixed.v32 < sessions/bt.cmd
[breakpoint] triggered on 0x20000461 (bars.asm:14 in __function_clamp)
#0  __function_clamp (bars.asm:14)
#1  __function_bar_height (bars.asm:41)  [0x20000488]
#2  main (mixed.c:36)  [0x20000425]
#3  ?? [0x20000002]
#4  ?? [0x10000008]
R0/d: 180
```

![Dix barres : des hauteurs calculées par de l'assembleur et du C qui s'appellent mutuellement](images/ch16-mixed.png)

(`#3` et `#4`, avec `??`, sont le code de démarrage de la cartouche et le BIOS. Avec un v32sim
antérieur à `20261128-dev`, `#2` affichait l'étiquette de boucle du compilateur,
`__function_main__for_10_start`, et non la fonction `main` ; la même session peut être lancée depuis
un fichier de commandes, `v32sim ... -C sessions/bt.cmd bin/mixed.v32`, qui depuis cette version
exécute aussi `continue`.)

v32lua suit la même convention : un programme Lua peut contenir de l'assembleur, voir le
[chapitre 16 de la série v32lua](../v32lua/16-advanced-features.fr.md#assembleur-en-ligne), et l'optimiseur
traite différemment les deux compilateurs (`v32opt --abi` et `-L lua`). Les fonctions en assembleur
de cette section ont été testées avec du C, pas avec du Lua.

> [!NOTE]
> v32cc ne crée pas de dossiers (`obj/` est créé par le Makefile). Sans `--asm-objects`,
> l'assembleur du compilateur n'a pas d'`extern` pour une fonction d'un autre fichier, et l'appel à
> `bar_height` était signalé comme `undefined reference`. Si un appel qui franchit la frontière ne se
> lie pas, vérifiez que les deux côtés écrivent l'étiquette de la même façon, avec le préfixe
> `__function_`, et qu'elle est `global` d'un côté et `extern` de l'autre.

## Fichiers d'adresses : -r et --symbols

Deux petits fichiers indiquent où les choses se sont retrouvées dans le programme. `-r FILE` (aussi
dans `v32asld`) écrit `index,value` pour **chaque mot qui contient une adresse** : le numéro du mot
dans le programme et l'adresse qu'il contient. Un chargeur qui place le programme ailleurs qu'à
l'adresse pour laquelle il a été assemblé a besoin exactement de cette liste pour ajouter la
différence. `--symbols FILE` écrit la **table des étiquettes** : `address,name,kind`, où `F` est une
étiquette dans le code et `D` une étiquette dans les données. Les deux sont écrits *en plus* du VBIN,
et ils sont la forme lisible par une machine de ce que montre `-g` :

```sh
$ v32as -r obj/standard.rel --symbols=obj/standard.sym -o obj/standard.vbin standard.asm
$ head -n 4 obj/standard.rel
12,0x2000002D
23,0x20000022
33,0x20000015
41,0x20000011
$ head -n 8 obj/standard.sym
0x20000000,_main,F
0x20000011,_row,F
0x20000015,_char,F
0x20000022,_row_done,F
0x2000002A,_idle,F
0x2000002D,_lines,D
0x20000030,_line_one,D
0x20000046,_line_two,D
```

`--symbols-all` (donné en même temps que `--symbols`) ajoute les étiquettes privées à un fichier,
sous la forme `function.local`, ainsi que celles du compilateur. Côté éditeur de liens
(`v32asld -r ... --symbols=...`), les fichiers décrivent l'ensemble du programme lié et, depuis
`20261128-dev`, ils disent la même chose que ceux d'un fichier unique : les `.labels` locales au
fichier sont omises sauf si `v32asld --symbols-all` est également donné (`v32as -C` les marque dans
le fichier objet, pour que l'éditeur de liens puisse les reconnaître), et les fonctions d'un fichier
objet écrit à la main sont listées à côté de celles du compilateur. Dans l'exemple `mixed` :

```sh
$ v32asld --symbols=obj/m.sym -o obj/m.vbin obj/mixed.v32ob obj/bars.v32ob
$ v32asld --symbols=obj/m-all.sym --symbols-all -o obj/m.vbin obj/mixed.v32ob obj/bars.v32ob
$ wc -l obj/m.sym obj/m-all.sym
  49 obj/m.sym
 124 obj/m-all.sym
 173 total
$ grep -E 'clamp|bar_height' obj/m.sym
0x20000461,__function_clamp,F
0x2000046E,__function_bar_height,F
```

(Les fichiers objets produits par un `v32as` antérieur à `20261128-dev` ne portent pas cette marque
et listent leurs étiquettes locales sous le nom que leur a donné l'assembleur, comme `_f__loop`.)

## Compilations de BIOS

Jusqu'ici, tout était une **cartouche**. Le BIOS est lui aussi un programme, assemblé pour l'adresse
`0x10000000` avec `-b` (`-c`, l'option par défaut, correspond à `0x20000000`, et `-O ADDR` à toute
autre adresse). La console démarre le CPU à `0x10000004` ; les quatre premiers mots sont le
**vecteur d'erreur**, où le CPU saute lors d'une erreur CPU avec les détails dans `R0` à `R3`
(chapitre [15](15-debugging.fr.md#erreurs-cpu)). Le BIOS appelle le premier mot de la cartouche. Une ROM
de BIOS a aussi besoin d'une texture et d'un son (« exactly 1 texture and 1 sound », dit `packrom`),
qui, pour le plus petit BIOS possible, ne sont que des bouche-trous.
[`mybios/bios.asm`](examples/ch16-advanced/mybios/bios.asm) est un BIOS minimal qui ne fait que deux
choses : afficher un écran vert pendant 30 trames puis démarrer la cartouche, ou peindre l'écran en
rouge quand une erreur survient (en laissant le code d'erreur en RAM). La partie importante est le
début :

```asm
%texture TEX_UNUSED "assets/texture.png"   ; une définition de BIOS doit contenir exactement une texture ...
%sound   SND_UNUSED "assets/silence.wav"      ; ... et exactement un son
...
; --- 0x10000000 : le vecteur d'erreur (4 mots) ---
    call  _error_handler
    wait                                ; le gestionnaire dessine ; l'écran l'affiche en fin de trame
    hlt                                 ; plus rien à faire : la console s'arrête

; --- 0x10000004 : là où la console démarre le CPU ---
_start:
```

`--build-scripts` écrit aussi un `Make.sh` pour un BIOS : il convertit la texture et le son, puis
empaquette la ROM. (Un son de BIOS dans un autre format est converti par
[MEDIAtoVIRCON](05-build-pipeline.fr.md#autres-formats-de-médias--mediatovircon), que le script lance avec
`--bios` pour faire respecter la limite des sons du BIOS.) Le Makefile
([`mybios/Makefile`](examples/ch16-advanced/mybios/Makefile)) construit le BIOS de cette façon, et les
deux cartouches de test directement :

```sh
$ make
v32as -b -g --build-scripts -o obj/bios.vbin bios.asm
NO_OPT=1 ./Make.sh
note: v32opt not used -- skipping the optimized (Opt) build

Assemble the ASM code
--------------------------

Convert the textures and sounds
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
v32as -g --rom-xml obj/cart.xml -o obj/cart.vbin cart.asm
mkdir -p bin
packrom obj/cart.xml -o bin/cart.v32
v32as -g -DFAIL --rom-xml obj/fail.xml -o obj/fail.vbin cart.asm
mkdir -p bin
packrom obj/fail.xml -o bin/fail.v32
$ ls bin
bios.v32
cart.v32
fail.v32
```

v32sim exécute votre propre BIOS avec `-B`, à la place du StandardBios. La première cartouche
démarre normalement ; la seconde est `cart.asm` compilé avec `-DFAIL`, qui divise par zéro :

```sh
$ v32sim -B bin/bios.v32 --fast -q -r -x --max-frames=100 --screenshot-at=60 --screenshot-file=obj/cart-%d.png bin/cart.v32 </dev/null; echo "exit status $?"
[screenshot] frame 60: wrote obj/cart-60.png
exit status 2
$ v32sim -B bin/bios.v32 --fast -q -r -x --max-frames=100 bin/fail.v32 </dev/null; echo "exit status $?"
[v32sim] system error 6 at IP=0x20000007
exit status 3
```

La seconde exécution s'arrête à l'erreur CPU, comme au chapitre 15. Dans une session, le vecteur
d'erreur et son gestionnaire s'exécutent, et l'on peut relire ce que le BIOS a enregistré
([`fail.cmd`](examples/ch16-advanced/mybios/fail.cmd)) :

```sh
$ cat fail.cmd
# a CPU error stops v32sim at the error vector; let the BIOS handler run to its WAIT, then look
continue
break 0x10000002
continue
print/d ram:0x0
print ram:0x1
screenshot obj/bios-fail.png
quit
$ v32sim -B bin/bios.v32 --fast -q --source bin/fail.v32 < fail.cmd
[breakpoint] triggered on 0x10000002 (bios.asm:16)
0x00000000/d: 6
0x00000001: 0x20000008
[screenshot] wrote obj/bios-fail.png
```

L'erreur 6 (une division par zéro) et l'adresse qui suit l'`idiv` fautif : le gestionnaire de
`bios.asm` les a écrites à partir de `R0` et `R1`.

![Les trois écrans du BIOS minimal : le sien, la cartouche, et le gestionnaire d'erreur](images/ch16-bios.png)

> [!WARNING]
> Un BIOS de ce genre est un **jouet**. Il ne dessine aucun logo, n'initialise rien, et sa texture
> est un bouche-trou : une cartouche qui dessine avec la texture du BIOS (comme le font les
> programmes qui incluent `text.asm`) n'affiche rien d'utile avec lui. Servez-vous-en pour apprendre
> comment la machine démarre, pas pour faire tourner vos jeux.

## --v32x, en bref

`--v32x` écrit le format **V32X** du système d'exploitation v32nix au lieu d'un VBIN : un en-tête
de 8 mots suivi du programme, pour du code qui s'exécute depuis la RAM (il faut donc `-O`). Les mots
de l'en-tête sont `V32X`, la version 1, la taille de l'en-tête, la taille du programme, les mots de
données qui suivent le programme (mis à zéro par `exec`), l'entrée, l'adresse de base et les
indicateurs :

```sh
$ v32as -O 0x100000 --v32x --v32x-data 0 -o obj/cart.v32x cart.asm
$ od -A d -t x4 obj/cart.v32x | head -n 3
0000000 58323356 00000001 00000008 00000008
0000016 00000000 00000000 00100000 00000000
0000032 4e000000 ff800000 60000202 62000200
```

(`0x58323356` correspond aux lettres `V32X` lues comme un mot petit-boutiste, suivies de `1`, de `8`
pour les 8 mots de l'en-tête, et de `8` pour le programme : les mêmes huit mots que dans
`cart.vbin`, avec un en-tête propre, puis l'entrée `0` et la base `0x100000`.) L'éditeur de liens a
la même option, `v32asld --v32x --data=N`. v32nix lui-même est un projet distinct ; c'est tout ce
que ce chapitre dit du format.

## Code machine : --hex

`v32as --hex` lit des mots de 32 bits écrits en hexadécimal au lieu d'assembleur, vérifie que ce sont des instructions et écrit le VBIN (il demande v32as `20261220-dev` ou plus récent). Un fichier dont le nom finit par `.hex` est lu ainsi sans l'option. [`hex/clear.hex`](examples/ch16-advanced/hex/clear.hex) est un programme entier en sept mots ; `;` commence un commentaire :

```text
62000202 FF0080FF       ; out GPU_ClearColor, 0xFF0080FF
62000200 00000010       ; out GPU_Command, GPUCommand_ClearScreen
04000000                ; wait
0A000000 20000000       ; jmp 0x20000000
```

Chaque mot d'instruction est formé des champs du [format d'instruction](../asmref.fr.md#format-des-instructions) : le code opération dans les bits 31 à 26, l'indicateur d'immédiat au bit 25, les registres dans les bits 24 à 17, le mode de `MOV` dans les bits 16 à 14 et le numéro de port dans les bits 13 à 0.

| Mot | Code opération | Indicateur d'immédiat | Port | Mot suivant |
|---|---|---|---|---|
| `62000202` | `0x18` `OUT` | 1 | `0x202` `GPU_ClearColor` | la couleur, orange |
| `62000200` | `0x18` `OUT` | 1 | `0x200` `GPU_Command` | `0x10`, effacer l'écran |
| `04000000` | `0x01` `WAIT` | 0 | | |
| `0A000000` | `0x02` `JMP` | 1 | | la première adresse de la cartouche |

Pour `out`, `0x18 << 26` vaut `0x60000000`, l'indicateur d'immédiat ajoute `0x02000000`, et le port s'ajoute en bas : `0x62000202`. Quand l'indicateur est mis, le mot suivant est l'opérande : ces quatre instructions occupent donc sept mots.

`--hex` ne peut pas écrire une définition de ROM ni se combiner avec `--pack` : [`clear.xml`](examples/ch16-advanced/hex/clear.xml) est donc écrit à la main ([chapitre 3](03-hello-world.fr.md#la-définition-de-rom-à-la-main)) :

```sh
$ v32as --hex clear.hex                     # writes clear.vbin
$ packrom clear.xml -o clear.v32
$ v32sim -B $BIOS clear.v32
```

L'écran est orange. `-T` fait le chemin inverse et écrit chaque instruction en commentaire, de quoi vérifier vos calculs :

```sh
$ v32as --hex -T -c clear.hex
OFFSET:      0x20000000
instruction: 0x62000202   ; out GPU_ClearColor, 0xFF0080FF
immediate:   0xFF0080FF
-----------------------
OFFSET:      0x20000002
instruction: 0x62000200   ; out GPU_Command, 16
immediate:   0x00000010
-----------------------
OFFSET:      0x20000004
instruction: 0x04000000   ; wait
-----------------------
OFFSET:      0x20000005
instruction: 0x0A000000   ; jmp 0x20000000
immediate:   0x20000000
-----------------------
```

Un mot que l'assembleur n'aurait jamais pu écrire est une erreur, et rien n'est écrit. Un fichier dont la deuxième ligne est `72000000`, après une instruction correcte :

```text
bad.hex:2: error: 0x72000000: CIF takes no immediate word (the immediate bit is set)
bad.hex:2: error: the immediate word of 0x72000000 is missing: its immediate bit is set and the input ends
v32as: 2 errors: nothing written
```

Les mots qui sont des données et non des instructions sont précédés de `data:`.

## Performances

Le cycle est l'unité d'un CPU Vircon32 : **une instruction coûte un cycle**, quelle qu'elle soit (il
y en a 250 000 par trame ; le chapitre [7](07-game-loop-and-timing.fr.md#le-budget-de-cycles) s'en sert).
L'exception est `movs` et `sets`, qui coûtent **un cycle par mot** déplacé ou rempli (le nombre
indiqué dans `CR`). Une multiplication coûte donc autant qu'un `mov`, un décalage n'est pas moins
cher qu'un `imul`, et une lecture en RAM coûte autant qu'une copie de registre : ce que vous
économisez, ce sont des **instructions**, autant que vous pouvez en retirer d'une boucle. Et le moyen
de le savoir n'est pas de deviner mais de compter, avec le compteur que fournit le matériel : lire
deux fois le port `TIM_CycleCounter` et faire la soustraction.
[`perf/bench.asm`](examples/ch16-advanced/perf/bench.asm) le fait pour douze petites expériences.
Voici la première, avec une paire de macros qui masque la lecture et la soustraction (le `in` qui lit
le compteur la seconde fois n'est pas imputé au test) :

```asm
%macro TIMER_START 0
    in    R10, TIM_CycleCounter
%endmacro
%macro TIMER_STOP 1
    in    R9, TIM_CycleCounter
    isub  R9, R10
    isub  R9, 1
    mov   [%1], R9
%endmacro

    ; copier 256 mots avec une boucle : 6 instructions par mot
    TIMER_START
    mov   R1, SRC
    mov   R2, DST
    mov   R3, N
.copy_loop:
    mov   R4, [R1]
    mov   [R2], R4
    iadd  R1, 1
    iadd  R2, 1
    isub  R3, 1
    jt    R3, .copy_loop
    TIMER_STOP T_COPY_LOOP
```

Le programme affiche les résultats à l'écran et les conserve en RAM. Compilez-le et lisez les 12
résultats (dans l'ordre du tableau ci-dessous) :

```sh
$ v32as -g --build-scripts -o obj/bench.vbin bench.asm
$ ./Make.sh | tail -n 1
BUILD SUCCESSFUL
$ v32sim -B $BIOS --fast -q -r --max-frames=300 --dump=12@0 --screenshot-at=30 --screenshot-file=obj/bench-%d.png bin/bench.v32 </dev/null 2>&1 | tr '\n' ' '
[screenshot] frame 30: wrote obj/bench-30.png 0 1539 259 1027 259 502 302 227 101 101 100 100
```

![Les résultats des douze expériences, en cycles](images/ch16-cycles.png)

Lisez-les en regard du nombre d'instructions :

| Test | Cycles | Pourquoi |
|---|---|---|
| rien (la mesure elle-même) | 0 | la macro soustrait son propre coût |
| copier 256 mots, boucle | 1539 | 6 instructions x 256 + 3 de préparation |
| copier 256 mots, `movs` | 259 | 3 `mov` de préparation + `movs` (1 cycle par mot) |
| remplir 256 mots, boucle | 1027 | 4 instructions x 256 + 3 |
| remplir 256 mots, `sets` | 259 | comme `movs` |
| somme de 1 à 100, en comptant **vers le haut** | 502 | 5 instructions par tour : addition, incrément, copie, comparaison, branchement |
| somme de 100 à 1, en comptant **vers le bas** | 302 | 3 par tour : le compteur *est* la condition de boucle |
| la même, déroulée 4 fois | 227 | 9 instructions pour 4 additions : un test pour quatre |
| 100 x `imul R0, 3` | 101 | un cycle chacun, plus le `mov` de préparation |
| 100 x `shl R0, 1` | 101 | **comme `imul`** : un décalage ne fait rien gagner |
| 100 x `mov R1, R2` | 100 | un cycle |
| 100 x `mov R1, [SRC]` | 100 | **comme une copie de registre** : la RAM n'est pas plus lente |

Quatre règles découlent du tableau, et ce sont justement elles que recherchait l'optimiseur de la
section précédente :

1. **`movs` et `sets`** pour les blocs : six fois plus rapides pour une copie, quatre fois pour un
   remplissage dans ce test, et l'écart grandit avec la taille du bloc (la boucle coûte 6 et 4
   cycles par mot, l'instruction 1).
2. **Comptez à rebours jusqu'à zéro** : `jt R1, loop` teste le compteur lui-même, alors qu'une
   boucle ascendante dépense un `mov`, une comparaison (`ile`) et le branchement. 502 est devenu 302
   en changeant la forme de la boucle et rien d'autre.
3. **Déroulez** uniquement quand le corps de la boucle est *petit* : ne garder qu'un quart des
   branchements a fait gagner 75 cycles sur 302, et cela coûte de la place en code (une trame n'a
   que 250 000 cycles, et une cartouche est elle aussi limitée).
4. **Ne remplacez pas `imul` par des décalages** pour la vitesse : cela ne fait rien gagner.
   Faites-le quand le décalage se lit mieux.

> [!TIP]
> Le `--frame-stats` de v32sim ([chapitre 15](15-debugging.fr.md#quel-est-le-poids-dune-trame----frame-stats))
> donne le même genre de chiffre pour la trame *entière* sans modifier le programme : les cycles par
> trame sur 250 000. Utilisez le compteur à l'intérieur du programme pour une partie, les
> statistiques pour l'ensemble.

## Et ensuite

C'était le dernier chapitre. Voici ce dont vous disposez désormais : une compilation qui produit des
cartouches (chapitre 5), des macros et des bibliothèques (6), la boucle, les graphismes, les entrées
et le son (7 à 10), trois jeux (11 à 13), les données et les sauvegardes (14), les outils pour
trouver vos bogues (15) et, ici, ceux qui permettent d'aller au-delà d'un seul fichier et d'un seul
dialecte. La référence de chaque instruction est [asmref](../asmref.fr.md), le manuel des outils est le
[README de v32as](https://github.com/wedge1020/v32as), et la série sœur consacrée aux compilateurs
est [v32lua](../v32lua/README.fr.md).

---

← [15. Débogage](15-debugging.fr.md) · [Index](README.fr.md)
