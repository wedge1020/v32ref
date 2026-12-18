[English](11-seeing-the-screen.md) | [Español](11-seeing-the-screen.es.md) | **Français**

# 11. Voir l'écran

v32sim dessine tout ce que dessine une cartouche, avec un modèle logiciel du GPU de la console : l'écran peut donc être examiné sans fenêtre d'émulateur, sous forme d'image PNG, avec une grille et des contours pour voir où les choses ont atterri, ou sous forme de texte quand le programme écrit avec la police du BIOS. Ce chapitre couvre les deux, et indique où s'arrête la vue texte.

Les programmes sont Pong, de la série v32as (graphismes et texte), et `typer`, du [chapitre 10](10-input-from-a-script.fr.md), qui affiche désormais son message BUSY en rouge. Les commandes pour Pong se lancent depuis `v32as/examples/pong`, les autres depuis leur dossier dans [`examples/`](examples/README.fr.md).

## Sommaire

- [Ce que dessine le modèle du GPU](#ce-que-dessine-le-modèle-du-gpu)
- [La commande screenshot](#la-commande-screenshot)
- [Des captures d'écran à des trames choisies : --screenshot-at](#des-captures-décran-à-des-trames-choisies----screenshot-at)
- [Quelle trame est la trame 60](#quelle-trame-est-la-trame-60)
- [Une grille : screengrid](#une-grille--screengrid)
- [Des contours : highlight](#des-contours--highlight)
- [L'écran texte : console](#lécran-texte--console)
- [Le texte que la console ne peut pas voir](#le-texte-que-la-console-ne-peut-pas-voir)
- [Les couleurs](#les-couleurs)
- [Résumé](#résumé)

## Ce que dessine le modèle du GPU

Le GPU de Vircon32 dessine des rectangles de texture (des « régions ») dans un tampon d'image de 640 × 360 : tels quels, agrandis, tournés, avec une couleur de multiplication et un mode de mélange, et au plus l'équivalent d'environ neuf écrans de pixels par trame (`GPU_RemainingPixels`). Le GPU de v32sim fait de même, avec le même échantillonnage au plus proche voisin, le même mélange et le même budget de pixels : un dessin que la console abandonnerait faute de pixels est donc abandonné dans v32sim aussi. Le modèle est conçu pour donner le même résultat sur chaque hôte, au bit près : une capture d'écran prise aujourd'hui peut être comparée octet par octet avec une autre prise l'an prochain, ou sur une autre machine.

Deux choses à savoir :

- v32sim peint paresseusement : les dessins sont mis en file et peints quand quelque chose a besoin des pixels (une capture d'écran, un état sauvegardé). Cela ne change rien de visible, seulement la vitesse. `--gpu-eager` peint chaque dessin immédiatement, si vous voulez comparer.
- `--turbo`, un `--fast` plus rapide pour les exécutions que personne ne regarde (voir « Turbo mode » dans le README de v32sim), peut abandonner les dessins en file d'un programme qui n'efface jamais l'écran, et le signale par un avertissement quand il prend une capture d'écran. Utilisez `--fast` pour les exécutions qui prennent des captures d'écran.

## La commande screenshot

`screenshot [FILE]` écrit l'écran dans un fichier PNG, tel qu'il est à cet instant. Sans nom, le fichier est `v32sim.DATESTAMP.png`. Le chapitre 3 s'en est servi sur `tally`. Dans une session, après un `run N` ou un `continue` qui s'arrête à la fin d'une trame, l'écran est la trame terminée. Après un point d'arrêt au milieu d'une trame, c'est ce que le programme a dessiné jusque-là : une façon de regarder une trame se construire, un dessin à la fois, avec `next`.

## Des captures d'écran à des trames choisies : --screenshot-at

Une exécution sans affichage prend des captures d'écran avec `--screenshot-at=FRAMES`, une liste de trames séparées par des virgules : `60`, un intervalle `60-90` (chacune de ses trames), ou un intervalle avec un pas `60-120/30`. `--screenshot-file=PATTERN` nomme les fichiers ; `%d` y devient le numéro de trame (le nom par défaut est `v32sim-shot-%05d.png`). L'écran titre de Pong, puis trois moments d'une partie :

```text
$ v32sim -r -q -x --fast --max-frames=20 --screenshot-at=10 --screenshot-file=title-%d.png bin/pong.v32 < /dev/null
[screenshot] frame 10: wrote title-10.png
$ v32sim -r -q -x --fast --max-frames=130 --input='START@30,UP@40-80' --screenshot-at=60-120/30 \
      --screenshot-file=play-%d.png bin/pong.v32 < /dev/null
[screenshot] frame 60: wrote play-60.png
[screenshot] frame 90: wrote play-90.png
[screenshot] frame 120: wrote play-120.png
```

![L'écran titre de Pong, trame 10 de la cartouche](images/ch11-pong-title.png)

Les lignes `[screenshot]` vont sur stderr. Avec `-x`, le code de sortie vaut 0 quand l'exécution a atteint sa limite de trames avec toutes les captures prises. Si `--max-frames` est trop petit, l'exécution continue jusqu'à ce que la dernière capture soit prise : un test ne peut donc pas en manquer une par erreur de calcul.

**Donnez toujours `--max-frames`.** Sans lui, un jeu qui ne s'arrête jamais tourne indéfiniment : les captures sont écrites, puis plus rien ne met fin à l'exécution.

## Quelle trame est la trame 60

`--screenshot-at`, comme `--input`, compte des **trames de cartouche** : la trame 0 est la première trame exécutée par la cartouche ([chapitre 1](01-introduction.fr.md#le-bios-et-les-deux-comptes-de-trames)). `run N`, dans une session, compte des trames de la console depuis la mise sous tension. Avec StubBios, elles diffèrent de deux : dans une session, `run 62` puis `screenshot` donne donc la même image que `--screenshot-at=60` :

```text
$ v32sim -r -q -x --fast --max-frames=100 --screenshot-at=60 --screenshot-file=stub-%d.png bin/tally.v32 < /dev/null
[screenshot] frame 60: wrote stub-60.png
$ printf 'run 62\nscreenshot run62.png\n' | v32sim -q --fast bin/tally.v32
[screenshot] wrote run62.png
$ cmp run62.png stub-60.png && echo same
same
```

Avec StandardBios, la cartouche démarre après un logo d'environ 250 trames. Le même `--screenshot-at=60` donne toujours la même image, et c'est tout l'intérêt de compter en trames de cartouche. Mais `--max-frames` compte des trames de la console : il doit donc laisser de la place pour le logo :

```text
$ v32sim -B /usr/local/Vircon32/Emulator/Bios/StandardBios.v32 -r -q -x --fast --max-frames=200 \
      --screenshot-at=60 --screenshot-file=std-%d.png bin/tally.v32 < /dev/null
[WARNING] --screenshot-at: no screenshot taken: the cartridge never started (the BIOS did not hand over to it before the run ended)
$ v32sim -B /usr/local/Vircon32/Emulator/Bios/StandardBios.v32 -r -q -x --fast --max-frames=300 \
      --screenshot-at=60 --screenshot-file=std-%d.png bin/tally.v32 < /dev/null
[screenshot] frame 60: wrote std-60.png
$ cmp std-60.png stub-60.png && echo same
same
```

## Une grille : screengrid

Quand un sprite est « décalé de quelques pixels », la question est : décalé par rapport à quoi ? `screengrid on` mêle une grille légère aux captures d'écran, avec les coordonnées en pixels le long des bords. Par défaut, il y a une ligne tous les 40 pixels, soit 16 colonnes sur 9 lignes. `screengrid 20` ou `screengrid 32 30` changent l'espacement, et `screengrid color yellow` ou `screengrid alpha 30` changent l'aspect. `screengrid` seul affiche les réglages :

```text
screengrid: off, every 40 x 40 pixels (16 columns, 9 rows), #00FF00 at 55%, labels on
noextra: off
```

La grille n'est peinte que sur le PNG. L'écran du programme, que celui-ci pourrait relire, ne la contient jamais. Sur la ligne de commande, `--screengrid` l'active pour chaque capture d'écran, et `--screengrid=20x20,color=yellow,alpha=30,nolabels` la configure.

## Des contours : highlight

`highlight TEXTURE:REGION [COLOUR]` entoure d'un contour chaque dessin d'une région de texture dans les captures d'écran : un pixel juste à l'extérieur de chaque quadrilatère, dessins agrandis et tournés compris. `bios:N` est une région de la texture du BIOS. Cela répond à « où est passé ce sprite ? » et à « combien y en a-t-il ? », même pour un sprite dessiné transparent, trop petit ou hors de l'écran.

Pong dessine ses raquettes, sa balle et le filet avec une seule région : la région 256 de la texture du BIOS, un unique pixel blanc, agrandi à la taille de chaque rectangle (c'est ce que fait le `lib/draw.asm` de la série v32as). Entourons-la en jaune, sur une grille :

```text
$ v32sim -q --fast --input='START@30,UP@40-80' bin/pong.v32 <<'EOF'
run 100
screengrid on
highlight bios:256 yellow
run 1
screenshot grid.png
screenshot --plain plain.png
highlight
EOF
[screenshot] wrote grid.png
[screenshot] wrote plain.png
highlight: on, 1 region, 18 outlines on the screen
  texture -1 region 256  #FFFF00
```

![Pong à la trame 101 de la console, avec une grille de 40 pixels et chaque dessin de la région 256 du BIOS entouré en jaune](images/ch11-pong-grid.png)

Dix-huit contours : les 15 tirets du filet, les deux raquettes, la balle. La raquette gauche est en haut, après 40 trames de Haut. La balle est vers x = 270, y = 175, en route vers la gauche. Les contours ne concernent que les quadrilatères dessinés après la commande `highlight`, c'est pourquoi le script exécute une trame de plus avant la capture. Les chiffres du score sont des caractères de la police du BIOS, une autre région : ils ne sont donc pas entourés.

`screenshot --plain` omet la grille et les contours pour une image. `noextra on` le fait pour chaque capture jusqu'à `noextra off`, en conservant les réglages. Sur la ligne de commande : `--highlight=bios:256:yellow,0:3` (séparés par des virgules) et `--noextra`. `highlight off` masque les contours et `highlight clear` les oublie.

## L'écran texte : console

Le [chapitre 4](04-looking-at-the-machine.fr.md#le-texte-à-lécran) a présenté `console` : le texte que le programme a dessiné avec la police du BIOS, relu sous forme de texte. Ce n'est pas de la reconnaissance de caractères. v32sim note chaque dessin d'une région de la police (numéro de région = code du caractère) et l'endroit où il a été dessiné. Les chapitres 9 et 10 s'en sont servis dans des scripts : `until "TEXT"` attend un texte, `expect console "TEXT"` le vérifie, et `--console` affiche l'écran texte à la fin d'une exécution sans affichage.

```text
$ v32sim -r -q -x --fast --max-frames=120 --kbd-input=sessions/keys.txt --console bin/typer.v32 < /dev/null

  TYPE A LINE AND PRESS ENTER

  > _

  LAST: from a file

  LINES 1
  KEYS  12
```

`console FILE` écrit le texte dans un fichier, pour le comparer avec `diff` à un écran attendu.

## Le texte que la console ne peut pas voir

Les caractères de la police du BIOS font 10 × 20 pixels, et l'écran en contient 64 × 18. La console est cette **grille** : un caractère n'est vu que s'il a été dessiné à une position de la grille, avec x multiple de 10 et y multiple de 20, sans mise à l'échelle. `typer` et `tally` écrivent à de telles positions. Pong centre son texte, et la console ne voit presque rien de son écran titre :

```text
$ v32sim -r -q -x --fast --max-frames=20 --console bin/pong.v32 < /dev/null









                          > 1 PLAYER <
```

Comparez avec la capture d'écran ci-dessus. La bibliothèque de texte de v32as centre une chaîne à x = 320 − 5 × longueur :

| Texte | Longueur | x | y | Sur la grille ? |
|---|---|---|---|---|
| `P O N G` | 7 | 285 | 100 | non (x) |
| `> 1 PLAYER <` | 12 | 260 | 180 | oui |
| `  2 PLAYERS  ` | 13 | 255 | 210 | non (x et y) |
| `UP/DOWN: MODE     START: PLAY` | 29 | 175 | 280 | non (x) |

Seul « 1 PLAYER », de longueur paire et avec un y multiple de 20, tombe sur la grille. Pendant une partie, les scores de Pong sont eux aussi hors de la grille, et `--console` n'affiche rien du tout.

La console est donc un outil pour les programmes qui écrivent du texte sur la grille : programmes en mode texte, surcouches de débogage, écran d'erreur de StubBios. Pour les autres programmes, un test regarde ailleurs :

- dans la **RAM** : l'état, les scores et les positions de Pong sont dans ses premiers mots (chapitres 10 et 12), et `expect` les vérifie ;
- dans les **pixels** : une capture d'écran comparée à une autre connue pour être juste (chapitre 12) ;
- dans **ce qui a été dessiné** : `stats` compte les dessins du GPU par région, et `expect stats` vérifie ces comptes.

## Les couleurs

La console garde la couleur de multiplication de chaque caractère qu'elle voit. `console --attrs` ajoute une grille après le texte, avec un chiffre hexadécimal par case : la couleur de la case parmi les 16 couleurs ANSI (0 noir, 1 rouge, ..., 7 gris clair, 8 à F les couleurs vives, F blanc), ou `.` pour une case vide. `typer` affiche BUSY en rouge après chaque ligne :

![typer après une ligne, avec BUSY en rouge](images/ch11-typer-busy.png)

```text
$ printf 'run 10\nkbd type "hi\\n"\nrun 12\nconsole --attrs\n' | v32sim -q --fast --v32kbd bin/typer.v32

  TYPE A LINE AND PRESS ENTER

  >

  LAST: hi

  LINES 1
  KEYS  3

  BUSY
-- fg --

..FFFF.F.FFFF.FFF.FFFFF.FFFFF

..F

..FFFFF.FF

..FFFFF.F
..FFFF..F

..9999
```

`9` est le rouge vif : `COLOR_RED` est un rouge pur, et la plus proche des 16 couleurs est la version vive. Un test peut maintenant vérifier qu'un mot est rouge, avec `grep` sur la grille. `console --attrs=all` ajoute une grille `-- bg --` pour les programmes qui dessinent un fond derrière chaque caractère (c'est le cas du terminal 80 × 24 de v32c++).

Pour *voir* les couleurs, `console color 16` (ou `256`, `true`) affiche le texte avec des codes d'échappement ANSI, pour un terminal ; `none` est la valeur par défaut de la commande. `--console-color=MODE` fait de même pour `--console` et `--tty`, et `--tty` choisit ce que le terminal sait afficher. Le caractère 20 de la police du BIOS est un bloc de curseur ; `console cursor COLOUR` ou `--cursor-color=COLOUR` le recolore, pour le distinguer du texte dans un terminal.

## Résumé

| Pour... | Utilisez |
|---|---|
| enregistrer l'écran maintenant | `screenshot [FILE]`, `screenshot --plain FILE` |
| l'enregistrer à des trames de cartouche | `--screenshot-at=60,100-120/10 --screenshot-file=shot-%d.png`, avec `--max-frames` |
| superposer une grille aux captures | `screengrid on`, `screengrid 20`, `--screengrid[=SPEC]` |
| entourer les dessins d'un sprite | `highlight TEX:REGION [COLOUR]`, `highlight bios:N`, `--highlight=T:R[:C]` |
| omettre la grille et les contours | `noextra on`, `--noextra` |
| lire le texte de la grille de la police du BIOS | `console`, `console FILE`, `--console`, `until`, `expect console` |
| vérifier les couleurs du texte | `console --attrs[=fg\|bg\|all]` |
| afficher le texte en couleur | `console color 16\|256\|true`, `--console-color=MODE` |

Le chapitre 12 réunit les chapitres 9 à 11 en tests pour trois jeux.

---

← [10. Des entrées depuis un script](10-input-from-a-script.fr.md) · [Index](README.fr.md) · [12. Tester un jeu](12-testing-a-game.fr.md) →
