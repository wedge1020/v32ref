[English](pico8-api.md) | [Español](pico8-api.es.md) | **Français**

# Référence de la couche PICO-8 et guide de portage

v32lua peut compiler des programmes **PICO-8** pour Vircon32. Ce n'est pas un
émulateur : le compilateur transforme le Lua de la cartouche en assembleur Vircon32
comme pour n'importe quel autre programme, et une couche de fonctions à la manière de
PICO-8 (écrite en partie en assembleur, en partie en Lua ajouté à votre programme)
fait correspondre le modèle de dessin, d'entrées, de son et de mémoire de PICO-8 au
GPU, au SPU et aux manettes de Vircon32. Cette page dit ce qu'est cette couche,
comment une cartouche y entre, ce que fait chaque fonction prise en charge sur ce
matériel, ce qu'elle coûte et ce qui manque, et se termine par la manière d'écrire de
*nouveaux* programmes à la manière de PICO-8 pour la console.

Elle décrit v32lua `20270101-release`, vérifié par rapport aux sources du compilateur
(`src/intrinsics/pico8*.c`, `src/pico8_*.c`, `src/runtime/pico8.s`,
`src/generator.c`) et au
[doc/PICO8.md](https://github.com/wedge1020/v32lua/blob/main/doc/PICO8.md) du projet amont.
L'API native se trouve dans [native-api.md](native-api.fr.md) ; le matériel dans la
[référence](../../asmref.fr.md).

## Sommaire

- [Ce qu'est la couche](#ce-quest-la-couche)
- [Faire entrer une cartouche](#faire-entrer-une-cartouche)
- [Écran, palette et panneaux latéraux](#écran-palette-et-panneaux-latéraux)
- [La boucle principale](#la-boucle-principale)
- [Référence des fonctions](#référence-des-fonctions)
  - [Dessin](#dessin)
  - [Texte](#texte)
  - [Entrées](#entrées)
  - [Tables, chaînes et valeurs](#tables-chaînes-et-valeurs)
  - [Mathématiques et opérations sur les bits](#mathématiques-et-opérations-sur-les-bits)
  - [Son](#son)
  - [Mémoire et sauvegardes](#mémoire-et-sauvegardes)
  - [Système](#système)
- [Carte de la mémoire](#carte-de-la-mémoire)
- [Synthèse sonore](#synthèse-sonore)
- [Pause](#pause)
- [Extensions de syntaxe](#extensions-de-syntaxe)
- [Performances](#performances)
- [Non pris en charge et différent](#non-pris-en-charge-et-différent)
- [Écrire du nouveau code à la manière de PICO-8 pour Vircon32](#écrire-du-nouveau-code-à-la-manière-de-pico-8-pour-vircon32)

## Ce qu'est la couche

```mermaid
flowchart LR
  A["game.p8 ou game.lua"] --> B["v32lua"]
  B --> C["game.asm : votre code,<br/>l'environnement d'exécution de la couche,<br/>le prélude en Lua"]
  B --> D["game_pico8.vtex<br/>planche de sprites + nuancier"]
  B --> E["shapes.vtex<br/>cercles pré-dessinés"]
  B --> F["fichiers .vsnd des SFX<br/>synthétisés à la compilation"]
  C --> G["assemble + packrom"]
  D --> G
  E --> G
  F --> G
```

Trois choses à retenir :

* **Les ressources sont figées à la compilation.** La planche de sprites devient une
  texture, les cercles sont pré-rendus dans une texture, et les 64 SFX de la cartouche
  sont synthétisés en son échantillonné, parce que le GPU et le SPU de Vircon32 ne
  dessinent et ne jouent que ce qui se trouve dans la cartouche. Tout ce qu'une
  cartouche PICO-8 fait à l'exécution qui *modifierait* ces ressources (écrire dans la
  planche de sprites, remapper la palette, écrire dans la mémoire du son avec `poke`)
  n'a aucun effet visible ni audible.
* **Les appels de formes et de texte sont des dessins du GPU.** Il n'y a pas de
  tampon d'image dans lequel écrire : `pset`, `rectfill`, `circfill`, `print` et `spr`
  deviennent tous des commandes GPU. Relire l'écran (`pget`, `sget` de ce que vous avez
  dessiné) est impossible, parce que le GPU ne permet pas de relecture.
* **Certaines fonctions intégrées sont des intrinsèques, d'autres sont en Lua.** Les
  plus sollicitées (`spr`, `map`, `add`, `rnd`, ...) sont compilées en ligne ou en
  routines assembleur ; les autres (`split`, `tostr`, `menuitem`, `oval`, ...) forment
  un petit *prélude* Lua ajouté à votre source *seulement si votre programme les
  mentionne et ne les définit pas lui-même*, si bien qu'une cartouche qui n'appelle
  jamais `split` ne paie rien.

Une fonction que vous définissez vous-même remplace la fonction intégrée de ce nom,
comme dans n'importe quel Lua.

## Faire entrer une cartouche

| Entrée | Ce qui se passe |
|---|---|
| `v32lua game.p8` | La section `__lua__` est compilée (toutes les autres lignes sont vidées, si bien que les numéros de ligne des erreurs correspondent au `.p8`). `__gfx__` devient la planche de sprites, `__gff__` les drapeaux, `__map__` la carte, `__sfx__` et `__music__` le son. L'API est détectée d'après l'extension. |
| `v32lua game.lua` contenant `--#p8 "game.p8"` | Le code vient du `.lua`, les ressources de la cartouche. Pour les cartouches exportées sans leur code. Placez l'indication en haut, comme `--#api`. |
| `v32lua game.lua` contenant `--#api "pico8"` (ou définissant `_draw` / `_update` / `_update60` en début de ligne) | Pas de ressources : planche de sprites vierge, carte vide, aucun drapeau, une banque de tons provisoire pour le son. |

Seul le format texte `.p8` est lu. Les sources et la documentation ne mentionnent
aucune prise en charge des cartouches `.p8.png` ni du format de code compressé que
PICO-8 peut stocker : exportez donc d'abord en texte depuis PICO-8. Les rangées 32 à
63 de la carte sont prises dans la moitié inférieure de `__gfx__`, comme dans la
mémoire partagée de PICO-8 ; les rangées finales entièrement nulles que PICO-8 omet
ne posent pas de problème.

Aucune modification n'est nécessaire : les options de ligne de commande l'emportent
sur les indications.

```sh
v32lua celeste.p8 --title "celeste" --rate 11025
```

Le titre est, dans l'ordre : `--title`, `--#title`, la première ligne de commentaire de
la cartouche (ce que PICO-8 affiche comme son nom), le nom du fichier ; toujours
précédé de `[PICO8] `. Fichiers de sortie, à côté du `.asm` : `<out>_pico8.vtex` (la
planche de sprites de 128 x 128 plus une rangée de 16 échantillons de couleur unie
qu'utilisent les primitives de formes, enregistrée comme texture 0, si bien qu'une
cartouche PICO-8 ne peut pas déclarer sa propre `--#texture`), une texture de formes
pour les cercles (seulement dans les cartouches qui dessinent des cercles),
`<out>_sfxNN.vsnd` pour chaque SFX synthétisé (ou huit sons provisoires
`pico8_toneN.vsnd` s'il n'y a pas de données sonores), et une texture de panneaux
quand une illustration personnalisée est utilisée. Tous sont listés dans le XML
généré ; voir le [chapitre 4](../04-build-pipeline.fr.md).

## Écran, palette et panneaux latéraux

L'écran de 128 x 128 de PICO-8 est dessiné à l'échelle **2,75x** (352 x 352) et
centré sur l'écran de 640 x 360 de Vircon32, au décalage (144, 4). Cela laisse une
bande de 144 pixels de chaque côté et 4 pixels au-dessus et au-dessous.

```text
 0                144                  496               640
 +-----------------+--------------------+-----------------+
 |  left panel     |   PICO-8 screen    |   right panel   |
 |  144 x 360      |   352 x 352        |   144 x 360     |
 |                 |   at (144, 4)      |                 |
 +-----------------+--------------------+-----------------+
```

Pourquoi des masques et des panneaux : le GPU de Vircon32 n'a **pas de rectangle de
découpe**, alors que PICO-8 découpe tout à son écran ; après chaque `_draw()`, la
couche redessine donc tout ce qui se trouve hors du canevas. Plutôt que des bandes
noires, le défaut est constitué de deux panneaux de pixel art original (un champ
d'étoiles et un vaisseau à gauche, un coucher de soleil sur une grille à droite, une
légende des commandes et le titre de la cartouche), générés à la compilation dans des
rangées libres de la texture des sprites, sans coût supplémentaire.

| Option | Effet |
|---|---|
| (par défaut) | Panneaux intégrés. |
| `--no-bezel` ou `--#bezel off` | Simples marges noires. |
| `--bezel art.png` ou `--#bezel "art.png"` | Votre propre illustration pour les deux panneaux. |

L'illustration personnalisée est **un seul PNG avec les deux panneaux côte à côte**
(moitié gauche = panneau gauche), si bien que l'image a des proportions de 4:5
(largeur : hauteur). Une image de 288 x 360 est dessinée pixel pour pixel ; les images
plus petites sont agrandies d'un facteur 360 / hauteur sans lissage (96 x 120 à 3x est
ce qu'utilisent les panneaux intégrés ; préférez des facteurs entiers) ; le maximum est
816 x 1020 et la largeur doit être paire. Toutes les couleurs et le RGBA sont permis
(les pixels transparents apparaissent en noir) ; le PNG doit être en 8 bits et **non
entrelacé** (GIMP : décochez « Interlacing (Adam7) ») ; un `.vtex` issu de
`png2vircon` fonctionne aussi. Un chemin relatif est cherché dans le répertoire
courant, puis à côté du source. L'illustration est une texture à part, elle ne prend
donc pas de place dans la planche de sprites ; le titre de la cartouche n'est pas
dessiné sur une illustration personnalisée (mettez-le dans l'image). Une valeur par
défaut pour tout le projet peut être réglée dans `inc/config.h`
(`V32LUA_DEFAULT_PICO8_BEZEL_FILE`).

**Palette.** Les 16 couleurs standard de PICO-8, figées dans la planche de sprites et
la rangée d'échantillons. Les arguments de couleur sont des indices de `0` à `15` (pris
modulo 16) ; l'indice 0 est transparent dans les **sprites**, comme dans l'état par
défaut de PICO-8, et jamais dans les échantillons utilisés pour les formes.

| 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|
| noir `#000000` | bleu foncé `#1D2B53` | violet foncé `#7E2553` | vert foncé `#008751` | brun `#AB5236` | gris foncé `#5F574F` | gris clair `#C2C3C7` | blanc `#FFF1E8` |

| 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 |
|---|---|---|---|---|---|---|---|
| rouge `#FF004D` | orange `#FFA300` | jaune `#FFEC27` | vert `#00E436` | bleu `#29ADFF` | lavande `#83769C` | rose `#FF77A8` | pêche clair `#FFCCAA` |

Comme les couleurs sont figées, **`pal()` et `palt()` ne font rien** (ils se
compilent, avec un avertissement) et la palette supplémentaire « secrète » est
absente. Les cartouches qui clignotent en échangeant la palette ne clignoteront pas.

## La boucle principale

`_init()` une fois ; puis, à chaque tic, `_update()`, puis `_draw()`, puis la
présentation.

```mermaid
flowchart TD
  S["mise sous tension"] --> T["code de niveau supérieur (carte et drapeaux déjà chargés)"]
  T --> I["_init() si elle est définie"]
  I --> L["début du tic : vérification de la pause, compteur de temps, musique"]
  L --> U["_update60() si elle est définie, sinon _update()"]
  U --> Q{"_draw tient-elle dans<br/>le reste de cette trame ?"}
  Q -- oui --> D["_draw()"]
  Q -- non --> W["WAIT : lancer _draw sur une nouvelle trame"]
  W --> D
  D --> P["présentation : masquer le dessin hors du canevas"]
  P --> K["cadence : WAIT jusqu'à ce que les trames du tic soient passées"]
  K --> L
```

* `_update()` s'exécute **30 fois par seconde** (deux trames Vircon32 par tic) ;
  `_update60()` **60 fois**. Si les deux existent, `_update60` l'emporte, comme dans
  PICO-8.
* Les tics sont cadencés par le compteur de trames matériel plutôt que par un nombre
  fixe de `WAIT`, si bien qu'un tic qui dure plus longtemps ne coûte davantage qu'une
  fois qu'il dépasse ses trames.
* **`_draw()` ne franchit jamais une frontière de trame.** Le GPU dessine
  directement dans l'image affichée, donc une trame terminée au milieu d'un dessin
  montrerait un écran à moitié dessiné (un fond sans sprites). Avant chaque `_draw()`,
  la boucle ajoute le coût du dessin précédent (plus 1/8) aux cycles déjà utilisés dans
  cette trame ; si cela dépasse 250 000 cycles, elle attend d'abord la trame suivante.
  Une cartouche trop lourde pour ses trames descend donc proprement à 20 ou 15 i/s,
  comme le fait PICO-8, au lieu de scintiller.
* Une cartouche peut ne définir aucune des trois : du code de niveau supérieur ou une
  `_init()` qui exécute sa propre boucle `while true do ... flip() end` fonctionne, et
  quand ce code se termine, la boucle de trames se contente d'entretenir la musique.
  Le code de niveau supérieur s'exécute avant `_init()`.
* Le temps : `time()` / `t()` comptent les trames PICO-8, ils restent donc immobiles
  pendant la pause.

## Référence des fonctions

Les « Remarques » indiquent ce qui diffère de PICO-8 ou ce que coûte l'appel sur
Vircon32. Les paramètres entre crochets sont facultatifs. `p` est un joueur de 0 à 3.

### Dessin

| Fonction | Remarques |
|---|---|
| `cls([c])` | Efface avec la couleur de palette `c` (0 par défaut) ; remet aussi le curseur de texte en (0,0). |
| `spr(n, x, y [, w, h [, flip_x, flip_y]])` | Dessine le sprite `n` (une cellule de 8 x 8 de la planche) à 2,75x ; `w`, `h` en cellules ; les retournements suivent la notion de vérité de Lua. `w`/`h` fractionnaires non pris en charge. **Chemin rapide** pour un seul sprite de 8 x 8 (`w`/`h` omis) : environ 75 cycles au lieu de 128. |
| `sspr(sx, sy, sw, sh, dx, dy [, dw, dh [, flip_x, flip_y]])` | Copie étirée depuis la planche. |
| `map([celx, cely, sx, sy, celw, celh, layer])` | Tous les arguments sont facultatifs (par défaut 0, 0, 0, 0, 128, 32). La tuile 0 n'est pas dessinée ; les cellules hors de la carte sont vides ; `layer` dessine les tuiles dont les drapeaux ont un bit en commun avec lui. Dessine les cellules lui-même (pas de `spr` par cellule), ne visite que les cellules qui peuvent atteindre l'écran, saute les mots de quatre cellules vides, environ 12 cycles par cellule (19 avec un filtre de couche). |
| `mget(x, y)`, `mset(x, y, v)` | Carte de 128 x 64 ; les lectures hors limites donnent 0, les écritures sont ignorées. En direct : `mset` est vu par `map` et par `peek`. |
| `fget(n [, f])`, `fset(n, [f,] v)` | Drapeaux de sprites issus de `__gff__`, modifiables à l'exécution. |
| `pset(x, y [, c])` | Un pixel, sous forme d'un dessin GPU d'un échantillon de couleur. |
| `line(x0, y0 [, x1, y1 [, c]])` | Une ligne de longueur nulle fait un pixel. `line(x1, y1 [, c])` continue à partir de la fin de la ligne précédente (le départ est (0,0) tant qu'aucune n'a été dessinée) ; `line()` fait que le prochain `line(x1, y1)` ne fait que régler ce point. |
| `rect`, `rectfill(x0, y0, x1, y1 [, c])` | Coins dans n'importe quel ordre. |
| `circ`, `circfill(x, y, r [, c])` | Les pixels propres à PICO-8 (son cercle par point milieu, tel que réimplémenté par zepto8, vérifié pixel pour pixel). Voir plus bas. |
| `oval`, `ovalfill(x0, y0, x1, y1 [, c])` | L'ellipse inscrite dans la boîte, dessinée à raison d'un segment par rangée. |
| `color([c])` | Règle le crayon. |
| `camera([x, y])` | Décalage de dessin. |
| `pal`, `palt`, `clip`, `fillp` | **Sans effet**, avec un avertissement chacun : les couleurs des sprites sont figées, le dessin n'est pas découpé, les motifs de remplissage sont dessinés en plein. |

Une couleur omise utilise le crayon ; une couleur *donnée* devient le crayon (la règle
de PICO-8). Tout est dessiné en unités de 128 x 128 ; la couche met à l'échelle.

**Les cercles sont dessinés en un seul dessin chacun, jusqu'au rayon 31.** Chaque rayon
jusqu'à 31 est pré-rendu à la compilation dans une petite texture (256 x 407,
seulement dans les cartouches qui dessinent des cercles), si bien qu'un cercle est un
seul dessin GPU teinté de sa couleur : de 4 à 33 fois moins de CPU que de le dessiner
point par point. Les cercles plus grands sont dessinés à partir de l'algorithme, un
rectangle par segment. Avec `--fast-circles` (ou `--#fast-circles`), un cercle plein de
rayon supérieur à 31 est le disque de rayon 31 agrandi (un dessin, environ 1,5 % des
pixels du bord diffèrent) ; les contours ne sont jamais approchés. Les cercles
entièrement hors du canevas ne sont pas dessinés et ceux qui franchissent un bord sont
rognés, parce que le GPU facture chaque dessin à sa taille entière sur le budget par
trame (9 écrans), qu'il tombe à l'écran ou non, et saute silencieusement tous les
dessins une fois le budget épuisé. Le fondu en cercle d'un jeu, fait de 270 disques qui
se chevauchent, coûtait 21 écrans sans rognage et 7,8 avec.

### Texte

| Fonction | Remarques |
|---|---|
| `print(s, x, y [, c])`, `print(s [, c])` | Dessine avec la police du BIOS teintée de la couleur de palette `c` (les lettres sont celles de la police du BIOS, pas de la police 3 x 5 de PICO-8). Sans coordonnées, le texte va au curseur et le second argument est la couleur. Les deux formes laissent le curseur au x du `print`, 6 px sous sa dernière ligne, et renvoient le x où le texte s'est terminé, mesuré en cellules PICO-8 (4 par caractère, 8 par glyphe large). Les caractères glyphes 128-153 de PICO-8 (glyphes de boutons, flèches, cœur, étoile...) sont dessinés comme des icônes de 7 x 5, larges de deux caractères. `\n` commence une nouvelle ligne. PICO-8 fait défiler l'écran quand un `print` au curseur dépasse le bas ; ici, le curseur reste sur la dernière ligne de texte (y = 122). |
| `?expr, ...` | Raccourci pour `print`. Voir la [syntaxe](#extensions-de-syntaxe). |
| `cursor([x, y [, c]])` | Règle le curseur (omis : 0, 0) et, avec `c`, le crayon ; renvoie les x, y et couleur précédents. Également visible aux adresses 0x5F26/0x5F27. |
| `chr(n)`, `ord(s [, i])`, `tostr(v [, hex])`, `tonum(s)` | Comme dans PICO-8. |
| `sub(s, i [, j])` | Le nom PICO-8 de `string.sub`. |
| `printh(s)` | Un bouchon : une vraie fonction qui ne fait rien. |

Les polices personnalisées (écrites à 0x5600 avec `poke`) ne sont pas prises en charge.

### Entrées

| Fonction | Remarques |
|---|---|
| `btn([i [, p]])` | Maintenu. `i` : 0 gauche, 1 droite, 2 haut, 3 bas, 4 **O** (**A** de Vircon32), 5 **X** (**B** de Vircon32). Sans `i`, un **champ de bits** des boutons 0 à 5. `p` sélectionne la manette 0-3. |
| `btnp([i [, p]])` | Vrai à la première trame d'un appui, puis à partir de la trame 15 toutes les 4 trames, comptées en trames PICO-8 (les cartouches à 30 i/s répètent donc selon leurs propres tics). |
| `stat(32)`, `stat(33)`, `stat(34)`, `mouse()` | La souris du devkit : demande un périphérique **v32io** (voir [native-api](native-api.fr.md#clavier-et-souris)). |
| `stat(30)`, `stat(31)` | Le clavier du devkit : demande un clavier v32io. |

Start met en pause ; les boutons X, Y, L et R de Vircon32 ne sont pas utilisés. Comme
PICO-8 a deux boutons d'action et Vircon32 un losange de quatre, la correspondance met
O sur **A** et X sur **B**.

> [!IMPORTANT]
> Les appels souris et clavier (`stat(30..34)`, `mouse()`) lisent un périphérique
> v32io (un clavier ou une souris USB déguisé en manette, ou un émulateur modifié).
> Sans lui, la cartouche se compile et tourne, mais le pointeur reste en (64, 64) et
> aucune touche n'est tapée ; une cartouche qui a besoin de la souris ne peut pas être
> jouée. Les codes de touches du clavier positionnent aussi des bits de manette :
> placez-le sur un port que la cartouche ne lit pas avec `btn()`, car un code
> contenant le bit Start met la cartouche en pause.

### Tables, chaînes et valeurs

| Fonction | Remarques |
|---|---|
| `add(t, v [, i])` | Ajoute à la fin, ou insère avant `i` en décalant vers le haut. Renvoie `v`. Sur `nil`, ne fait rien. |
| `del(t, v)` | Retire le premier élément `== v` (les chaînes se comparent par leur contenu). |
| `deli(t [, i])` | Retire par indice (le dernier par défaut). |
| `count(t)` | Longueur. **`count(t, v)` n'est pas pris en charge.** |
| `foreach(t, f)`, `all(t)` | Supprimer l'élément courant pendant l'itération est sans danger, comme dans PICO-8. `for v in all(t)` est compilé en ligne (environ 25 cycles par élément au lieu de 70, sans allocation). Utiliser `all(t)` ailleurs (`local it = all(t)`, le passer en argument) renvoie la fermeture d'itération de PICO-8, qui prend à chaque appel un bloc du tas qui n'est **jamais libéré** : gardez cela hors du code exécuté à chaque trame. |
| `split(s [, sep [, convert]])` | Une seule passe native quand le séparateur fait un caractère (une chaîne de 2 Ko prenait auparavant environ 7M cycles). |
| `unpack(t [, i [, j]])` | Déploiement complet en valeurs multiples en position de dernier argument, de `return`, de constructeur et d'affectation (jusqu'à 32 valeurs). |
| `assert(v [, msg])` | Un `assert` qui échoue affiche « assertion failed » et le message, puis arrête. |
| `menuitem(i [, label, fn])` | Ajoute une entrée au menu de pause (voir [Pause](#pause)). |
| `_ENV[name]` | Lit ou écrit la globale nommée `name` (seules existent les globales que le programme utilise par leur nom), plus les fonctions de dessin intégrées `rect rectfill line pset circ circfill spr sspr map print pal palt clip fillp camera color cls`, pour les cartouches qui les appellent par leur nom. |
| `type`, `tostring`, `tonumber`, `pairs`, `ipairs`, `setmetatable`..., `string.*`, `math.*`, `table.*` | Les fonctions intégrées du langage natif fonctionnent toujours (voir [native-api](native-api.fr.md#fonctions-intégrées-du-langage-et-bibliothèque-standard)), avec les mêmes écarts (`find`/`gsub` simples, pas de `pcall`). |

`add`, `del`, `count` et `foreach` sur `nil` ne font rien (`count` vaut 0), comme
dans PICO-8. Les chaînes numériques sont acceptées partout où une fonction intégrée
attend un nombre.

### Mathématiques et opérations sur les bits

| Fonction | Remarques |
|---|---|
| `flr`, `ceil`, `abs`, `sqrt` | `sqrt` d'un nombre négatif vaut 0. Les arguments manquants de `min`/`max` comptent pour 0 : `max(x)` équivaut à `max(x, 0)`. |
| `min`, `max`, `mid(a, b, c)`, `sgn` | |
| `sin`, `cos`, `tan` | Prennent des **tours** (0-1 fait un cercle complet). `sin` est inversé, comme dans PICO-8. |
| `atan2(dx, dy)` | Tours dans [0, 1), dans l'espace de l'écran (y vers le bas) : `atan2(cos(a), sin(a)) == a` ; `atan2(0, 0)` vaut 0,25. |
| `rnd([x])`, `srand(s)` | Le générateur reçoit une graine tirée de l'horloge au démarrage. |
| `band bor bxor bnot shl shr lshr rotl rotr` | Virgule fixe 16.16 comme les opérateurs ; de vraies fonctions, donc utilisables comme valeurs. |

Les nombres de PICO-8 sont en virgule fixe 16.16 ; ici, ce sont des **float32** avec
l'arrondi des littéraux de PICO-8 (voir la [syntaxe](#extensions-de-syntaxe)). Les
conséquences : un float32 a 24 bits significatifs là où PICO-8 en a 32, si bien
qu'une grande partie entière laisse moins de bits pour la partie fractionnaire ; et,
d'après ce que montrent la documentation et les sources, l'arithmétique est un simple
calcul flottant, donc le rebouclage de la virgule fixe à +-32768 n'est pas reproduit
pour `+`, `-`, `*`. Les opérateurs bit à bit, eux, travaillent bien sur la
représentation 16.16.

### Son

| Fonction | Remarques |
|---|---|
| `sfx(n [, channel])` | Joue le SFX `n` sur le canal SPU 4 + `channel` (un canal libre parmi 4-7 s'il est omis). Un SFX en boucle boucle jusqu'à ce qu'on l'arrête. `sfx(-1 [, channel])` arrête ; `sfx(-2, channel)` laisse une boucle se terminer. Les arguments de décalage et de longueur sont acceptés avec un avertissement et ignorés. |
| `music(n)` | Démarre le motif `n`, séquencé à l'exécution à partir des SFX sur les canaux SPU 0-3. Un `n` calculé fonctionne. Les arguments de fondu et de masque de canaux sont ignorés. |

### Mémoire et sauvegardes

| Fonction | Remarques |
|---|---|
| `peek(a [, n])`, `peek2`, `peek4`, `poke(a, v [, ...])`, `poke2`, `poke4`, `@a`, `%a`, `$a` | Sur une RAM émulée de 64 Ko disposée comme celle de PICO-8 ([carte](#carte-de-la-mémoire)). `peek(a, n)` renvoie jusqu'à 8 valeurs ; `poke` en accepte plusieurs. `peek2`/`poke2` sont en 16 bits signés, `peek4`/`poke4` donnent les bits bruts 16.16. |
| `memcpy(dest, src, len)`, `memset(dest, v, len)` | Même RAM. Les écritures dans la zone de l'écran sont **dessinées**. |
| `reload([dest, src, len])` | Copie à partir des données de la cartouche *telles que compilées* (avant tout `poke`/`mset`/`fset`) ; sans argument, restaure 0x0000-0x42FF. Charger depuis un autre fichier de cartouche ne fait rien, avec un avertissement. |
| `cstore(...)` | Ne fait rien, avec un avertissement. |
| `sget(x, y)`, `sset(x, y [, c])` | La planche en mémoire ; `sset` n'est **pas** vu par `spr`/`map`, qui dessinent la planche telle que compilée. |
| `cartdata(id)`, `dget(n)`, `dset(n, v)` | 64 nombres persistants à 0x5E00, sauvegardés sur la carte mémoire. `cartdata` réserve la carte pour `id` (un hachage est stocké avec les données, si bien que la sauvegarde d'une autre cartouche n'est pas prise pour la vôtre) ; si la carte contient déjà les données de cet identifiant, elles sont chargées et `cartdata` renvoie vrai. Sans carte, `dget`/`dset` fonctionnent pour la session seulement. |

La mémoire est créée la première fois que l'une de ces fonctions est utilisée, si bien
que les cartouches qui ne s'en servent jamais ne paient rien.

### Système

| Fonction | Remarques |
|---|---|
| `flip()` | Affiche la trame dessinée jusqu'ici et attend une trame PICO-8 (1/30 s, ou 1/60 avec `_update60`), en gardant la musique à l'heure : pour les cartouches qui ont leur propre boucle. Lit aussi les périphériques v32io s'ils sont utilisés. |
| `run()` | Redémarre la cartouche : valeurs matérielles par défaut (texture -1, région 0, son -1, canal 0, manette 0), tous les sons arrêtés, couleur de multiplication blanche, mélange alpha, écran noir, puis la première instruction à la trame suivante avec une pile neuve. Les valeurs de `cartdata` survivent ; la chaîne de paramètres n'est pas transmise. |
| `time()`, `t()` | Secondes depuis le démarrage, comptées en trames PICO-8, immobiles pendant la pause. |
| `stat(n)` | Voir ci-dessous. |

`stat(n)` est une vraie fonction (utilisable comme valeur) :

| `n` | Valeur |
|---|---|
| 0 | Mémoire Lua en Ko (tas utilisé). |
| 1 | CPU utilisé pendant ce tic, en fraction de son budget (au-dessus de 1 = dépassement). Le temps passé à attendre une trame, en pause et à l'intérieur de `flip()` n'est pas compté. |
| 5 | Identifiant de version, 43. |
| 7, 8 | Fréquence de trames (30 ou 60). 9 : 60. |
| 16-19, 46-49 | Indice du SFX joué sur le canal 0-3, -1 s'il n'y en a pas. |
| 24, 54 | Motif musical, -1 s'il n'y en a pas. 57 : vrai pendant que la musique joue. |
| 80-85, 90-95 | Année, mois, jour, heure, minute, seconde de l'horloge de la console (heure locale et UTC sont identiques). |
| 30, 31 | File de texte du clavier du devkit (demande v32kbd) : `stat(30)` est vrai tant qu'un caractère attend (sans le consommer), `stat(31)` le prend. |
| 32-34 | x, y de la souris du devkit (0-127) et boutons (1 gauche + 2 droit + 4 milieu) ; demande v32mouse. |
| 4, 6 | `""`. 110 : `false`. 100, 101 : `nil`. |
| tout le reste | 0. Non suivis : la note sur un canal (20-23, 50-53) vaut -1, les compteurs de motif et de tics (25, 26, 55, 56) valent 0, `stat(2)` et `stat(28)` ne sont pas implémentés. |

La souris est activée par un `stat(32)`-`stat(34)` littéral (ou un
`poke(0x5f2d, ...)`) dans le source ; le clavier par un `stat(30)` / `stat(31)`
littéral. `stat(i)` avec un `i` calculé ne les lit que si la cartouche contient l'un
de ces appels.

## Carte de la mémoire

`peek`/`poke` adressent une RAM de 64 Ko disposée comme celle de PICO-8, qui reboucle
sur 16 bits (`0x8000` et le `-32768` en virgule fixe sont la même adresse).

| Adresse | Contenu |
|---|---|
| 0x0000-0x0FFF | Sprites 0-127 |
| 0x1000-0x2FFF | La carte (rangées 32-63 à 0x1000, partagées avec les sprites 128-255 ; rangées 0-31 à 0x2000). **En direct** : `poke` change ce que voient `mget`/`map`, `mset` ce que lit `peek` |
| 0x3000-0x30FF | Drapeaux des sprites, **en direct** (`fget`/`fset`) |
| 0x3100-0x42FF | Musique et SFX au format de PICO-8 |
| 0x4300-0x5DFF | Usage général (et zone de la police personnalisée) |
| 0x5E00-0x5EFF | Stockage de `cartdata` (`dget`/`dset` y sont des `peek4`/`poke4`) |
| 0x5F00-0x5F3F | État de dessin avec les valeurs par défaut de PICO-8 ; le crayon (0x5F25) et la caméra (0x5F28-0x5F2B) sont **en direct** |
| 0x5F4C-0x5F4F | Boutons des joueurs 0-3, **en direct**, en lecture seule |
| 0x6000-0x7FFF | L'écran : les écritures (`poke`, `memset`, `memcpy`) sont **dessinées** ; `cls` le remplit aussi. Un `memset` de rangées entières avec un octet dont les deux pixels sont identiques (l'idiome `memset(0x6000, 0, 0x2000)`) fait au plus 3 dessins |
| 0x8000-0xFFFF | Mémoire haute |

Limites : les sprites et le son sont rendus à la compilation, donc écrire dans la
planche de sprites, les registres de palette ou les données sonores ne change rien de
ce qu'on voit ou entend ; et lire l'écran renvoie ce qui a été *écrit* dans la mémoire
de l'écran, et non ce qu'ont dessiné `spr`/`rect`/`print`. Comme la première
utilisation d'une fonction mémoire fait placer par le compilateur la planche de
sprites et les données sonores en ROM, dans la disposition de PICO-8 (ce que lisent
`peek` et `reload`), les cartouches qui n'utilisent pas la mémoire sont plus petites.

## Synthèse sonore

Quand `__sfx__` / `__music__` sont disponibles (un `.p8`, ou `--#p8`), le compilateur
synthétise les 64 SFX dans des fichiers `<output>_sfxNN.vsnd` et l'environnement
d'exécution les joue. Le synthétiseur suit le modèle documenté de PICO-8 : 8 formes
d'onde (formes modelées sur zepto8), 8 effets (glissando, vibrato, chute, fondu
d'entrée/de sortie, arpège rapide et lent) et des instruments personnalisés. C'est
une **approximation** : les commutateurs de filtre de l'éditeur de SFX (noiz, buzz,
detune, reverb, dampen) sont ignorés, un glissando ne se poursuit pas d'un motif à
l'autre, et il n'a pas été comparé de près avec PICO-8.

La musique n'est **pas pré-rendue** : `music(n)` est séquencé à l'exécution, motif par
motif, sur les canaux SPU 0-3 (un par canal musical de PICO-8), en suivant les drapeaux
de début de boucle, de fin de boucle et d'arrêt, si bien que la musique ne coûte aucune
donnée sonore au-delà de ses SFX. Chaque motif dure un nombre entier de trames (le tic
est de 1/120 s, 0,4 % plus lent que celui de PICO-8) et le SPU mixe le son d'une trame
à la fin de la trame, si bien que le motif suivant commence exactement là où le
précédent s'est terminé. Une mise à jour du jeu qui dépasse la trame où se termine un
motif lance le suivant en retard, à la position qu'il aurait atteinte.

Fréquence d'échantillonnage : `--rate N` ou `--#rate N` (la même option s'applique aux
cartouches TIC-80). 22050 par défaut (`V32LUA_DEFAULT_PICO8_RATE` dans `inc/config.h`).

| `--rate` | Données sonores d'une grosse cartouche (Celeste) | Remarques |
|---|---|---|
| `22050` | 18 Mo | La fréquence propre à PICO-8 ; la valeur par défaut |
| `11025` | 9 Mo | Lo-fi : le SPU joue les échantillons sans interpolation, donc un son joué au quart de la vitesse a des images audibles autour de 10 kHz |
| `44100` | 36 Mo | La plus propre |

Le son est la plus grosse partie d'une cartouche ; c'est le premier bouton à tourner
quand une cartouche est trop grosse. Sans aucune donnée sonore (un simple `.lua`),
`sfx(n)` joue l'un de huit tons provisoires générés (`n & 7`) et `music(n)` en joue un
en boucle ; voir
[PICO8_SFX_SOUND_BANK.md](https://github.com/wedge1020/v32lua/blob/main/doc/PICO8_SFX_SOUND_BANK.md).

## Pause

Start sur la première manette met en pause : le code de la cartouche s'arrête, les
canaux du SPU se mettent en pause, la dernière trame reste à l'écran, assombrie, avec
« - PAUSED - », et un nouvel appui sur Start reprend. La musique repart là où elle
s'était arrêtée (l'horloge du séquenceur est avancée du temps passé en pause), et les
boucles `flip()` vérifient aussi la pause.

Une cartouche qui enregistre des entrées `menuitem()` reçoit à la place le menu de pause
de PICO-8 : « continue », les éléments de la cartouche (emplacements 1 à 5), puis
« reset cart ».

* Haut/bas choisissent ; O ou X sélectionne ; Start ferme le menu.
* Sélectionner un élément appelle sa fonction de rappel avec 32 ; le menu ne reste
  ouvert que si la fonction de rappel renvoie vrai.
* Gauche/droite sur un élément appellent sa fonction de rappel avec 1 / 2 et le menu
  reste ouvert.
* « reset cart » redémarre la cartouche comme le fait `run()` ; la caméra et la couleur
  du crayon sont restaurées quand le menu se ferme.

## Extensions de syntaxe

Disponibles chaque fois que l'API PICO-8 est sélectionnée (un `.p8`, `--#api "pico8"`,
`--api pico8`) ; sinon, l'analyseur lexical les rejette avec un message qui vous dit
d'ajouter `--#api pico8`. **Placez `--#api` ou `--#p8` au-dessus de la première
utilisation.**

| Syntaxe | Signification |
|---|---|
| `!=` | `~=` |
| `+= -= *= /= %= ..= ^= \=` | Affectation composée ; `\=` est l'affectation par division entière. |
| `a \ b` | Division entière (par défaut). |
| `if (cond) stmt` | Sans `then` : le **reste de la ligne** est le corps (plusieurs instructions, `return v`, `else`, d'autres raccourcis, tout fonctionne). Un corps qui ouvre une parenthèse ou un bloc continue jusqu'à sa fermeture ; un `end` qui ferme un bloc englobant termine d'abord le corps. La condition doit être une seule expression entre parenthèses, suivie sur la même ligne d'une instruction. |
| `while (cond) stmt` | De même, sans `do`. |
| `?expr, ...` | `print`. |
| Glyphes de boutons (gauche, droite, haut, bas, O, X) | Les nombres 0 à 5 dans le code ; dans les **chaînes**, un glyphe devient son unique caractère P8SCII (128-153), donc `#"<glyph>" == 1`. |
| `f"str"`, `f{...}` | Appel avec un littéral de chaîne ou de table, comme en Lua. |
| `rnd"128"`, `sfx"38"`, `music"-1"` | Chaînes numériques partout où une fonction intégrée attend un nombre. |
| `@a`, `%a`, `$a` | `peek(a)`, `peek2(a)`, `peek4(a)`. |
| `& \| ~ ^^ << >> >>> <<> >><` et `~`, avec `&= \|= ^^= <<= >>= >>>= <<>= >><=` | Bit à bit sur la virgule fixe 16.16 : `>>` est arithmétique, `>>>` logique, `<<>`/`>><` font une rotation ; les fractions participent (`0.5 \| 1 == 1.5`). |
| `0b1010`, `0b1.1`, `0x0.8` | Littéraux binaires et hexadécimaux fractionnaires ; les littéraux hexadécimaux `0x8000`-`0xffff.ffff` sont négatifs (`0xffff == -1`). |
| `//` | Commence ici un **commentaire de ligne** (c'est la division entière hors du mode PICO-8). |
| `unpack(split"72,32,56")` comme dernier argument d'une fonction intégrée | Déployé à la compilation. `...` comme dernier argument d'une fonction intégrée est étalé. |
| `\ddd`, `\xHH` | Séquences d'échappement dans les chaînes. |

Les littéraux numériques prennent la valeur 16.16 de PICO-8, le multiple de 1/65536 le
plus proche : `0.1` vaut `0x0.199a`. Il en va de même d'un nombre que `split()` lit dans
une chaîne. Ce n'est pas cosmétique : avec de simples littéraux flottants, ajouter `0.4`
quatre fois puis le soustraire quatre fois laissait 6e-8, et le joueur d'un jeu dérivait
d'un pixel à la fois ; avec des littéraux 16.16, le résultat vaut exactement 0. Les
produits et les quotients ne sont pas arrondis à la grille.

La réécriture des `if` abrégés est une passe sur le source (`pico8_shorthand.c`) qui
conserve les mêmes lignes, si bien que les numéros de ligne des erreurs ne bougent pas.

## Performances

Les chemins les plus sollicités dans la plupart des cartouches sont l'accès aux champs
de tables, les tableaux et les boucles `all()`. Celeste tourne à ses 30 mises à jour par
seconde complètes dans le banc de test du projet ; les moteurs qui testent chaque objet
contre chaque autre plusieurs fois par trame tournent à environ la moitié de la vitesse.

Ce qui aide, et pourquoi :

* **`for v in all(t)`** est compilé en ligne ; gardez-le comme en-tête de `for`.
* **Les petits sprites.** Utilisez la forme de `spr` à un seul sprite 8x8.
* **`map` est bon marché par cellule** ; de grandes fenêtres `celw` x `celh` ne sont pas
  gratuites, mais les cellules hors de l'écran ne coûtent rien et les mots vides sont
  sautés.
* **Les cercles jusqu'au rayon 31** sont un seul dessin ; les plus grands demandent un
  dessin par segment de pixels, sauf si vous acceptez `--fast-circles`.
* **Les comparaisons avec des littéraux.** `x == "literal"` est tranché en ligne (les
  littéraux de chaîne sont internés), si bien que des chaînes de tests comme
  `if obj.name == "ant"` ne coûtent presque rien ; une chaîne construite à l'exécution
  demande une comparaison de contenu.
* **N'allouez pas à chaque trame.** Le tas par défaut n'a pas de ramasse-miettes. Une
  cartouche qui construit du texte à chaque trame (`print("score "..score)`) fuit un
  peu à chaque trame ; compilez avec `--gc arena` et encadrez `_draw()` par
  `arena.mark()` / `arena.release(m)`, ou compilez avec `--gc marksweep`, qui ne
  demande aucune modification de la cartouche et fait le ménage de temps en temps (voir
  le [chapitre 13](../13-memory-and-arenas.fr.md)). Les cartouches écrites pour PICO-8
  comptent sur son ramasse-miettes, ce mode leur convient donc.
* **Surveillez le budget du GPU**, pas seulement le CPU : le dessin hors du canevas est
  quand même facturé.
* Mesurez avec `stat(1)` (fraction de CPU) et `stat(0)` (tas).

Chiffres du banc de test amont sur 1 800 trames avec les mêmes entrées aléatoires :
Celeste de 127k à 100k cycles par mise à jour, froggo de 383k à 327k (de 766 trames en
dépassement à 21), un troisième moteur de 919k à 811k.

## Non pris en charge et différent

| Fonctionnalité | État |
|---|---|
| `pal`, `palt` | Acceptées, sans effet (un avertissement). |
| `clip`, `fillp` | Acceptées, sans effet (un avertissement). |
| `pget` | Non définie (erreur de compilation : fonction non déclarée). |
| Écritures dans la planche de sprites, les registres de palette et la mémoire du son | Aucun effet visible ni audible. |
| Relecture de l'écran | Ne renvoie que ce qui a été écrit dans la mémoire de l'écran. |
| Polices personnalisées (0x5600), défilement de l'écran quand le texte déborde | Non. |
| Largeurs fractionnaires pour `spr` (`spr(n, x, y, 0.5)`) | Non. |
| `reload` depuis une autre cartouche, jeux sur plusieurs cartouches, `cstore` | Non (avertissement). |
| `count(t, v)` | Non. |
| `stat(2)`, `stat(28)`, notes des canaux et compteurs de motifs | Valeurs fixes. |
| Filtres de l'éditeur de SFX (noiz, buzz, detune, reverb, dampen) | Ignorés ; les glissandos ne traversent pas les motifs. |
| Fondu et masque de `music()` ; décalage et longueur de `sfx()` | Ignorés. |
| `extcmd`, `tline`, `serial`, `cocreate`/`coresume`/`yield` | Non déclarées. **Pas de coroutines.** |
| `pcall`, `error`, `select`, `next` | Non déclarées. |
| Rebouclage 16.16 sur `+ - *` | Non reproduit (les nombres sont des float32). |
| `printh` | Bouchon. |

En dehors du son et des ressources, les causes se ramènent presque toutes aux deux
mêmes : le GPU n'a ni découpe, ni palette, ni motif, ni relecture, et une cartouche ne
peut pas modifier ses propres ressources pendant son exécution.

## Écrire du nouveau code à la manière de PICO-8 pour Vircon32

Vous n'avez pas besoin d'un fichier `.p8` : un simple `.lua` avec `--#api "pico8"` en
tête est un programme PICO-8 avec une planche de sprites vierge. C'est un moyen rapide
d'avoir sur la console l'agréable modèle de dessin et d'entrées de PICO-8, avec la
vitesse de Vircon32 et la possibilité d'y mêler des fonctionnalités natives
(`ioports.*`, `system.*`, `arena.*`, `kbd.*`, `mouse()` fonctionnent toujours ;
`music.*`, `sfx.*`, `memcard.*` et `tilemap.*` **non** : ils se compilent en recherches
mortes, et seul `memcard[...]` est rejeté).

[`examples/api-pico8/bounce.lua`](../examples/api-pico8/bounce.lua) est un programme
complet qui utilise la couche, avec des `if` abrégés, des affectations composées,
`for ... in all()` et `?` :

```lua
--#api "pico8"
--#title "PICO-8 style bounce"
-- Pas de cartouche .p8 ici, donc pas de planche de sprites : tout est dessiné avec
-- les primitives de formes.  Compilez avec :  v32lua bounce.lua

balls = {}
score = 0

function _init()
  for i = 1, 6 do
    add(balls, {x = 20 + i * 14, y = 20, dx = 0.5 + i * 0.2, dy = 0, c = 8 + i % 7})
  end
end

function _update()
  if (btnp(4)) sfx(0)                 -- O (A sur Vircon32) : un bip
  if (btn(0)) score -= 1              -- gauche
  if (btn(1)) score += 1              -- droite
  for b in all(balls) do
    b.dy += 0.15                      -- gravité
    b.x += b.dx
    b.y += b.dy
    if (b.y > 120) b.y = 120 b.dy = -b.dy * 0.9
    if (b.x < 4 or b.x > 123) b.dx = -b.dx
  end
end

function _draw()
  cls(1)
  rectfill(0, 124, 127, 127, 5)
  for b in all(balls) do
    circfill(b.x, b.y, 3, b.c)
  end
  print("score "..score, 2, 2, 7)
  ?"d-pad left/right", 2, 10
end
```

Compilez-le comme n'importe quel projet v32lua (le compilateur écrit aussi `Make.sh` /
`Make.bat`, voir le [chapitre 4](../04-build-pipeline.fr.md)) :

```sh
v32lua -o obj/bounce.asm bounce.lua
```

La sortie comprend `bounce_pico8.vtex` (la planche de sprites vide et le nuancier), une
texture de formes pour les cercles, et huit sons de tons provisoires pour `sfx(0)` ;
tous sont nommés dans `bounce.xml`.

[`examples/api-pico8/tiny.p8`](../examples/api-pico8/tiny.p8) est une vraie cartouche
minimale (un sprite de smiley, déplacé avec la croix directionnelle) qui montre la voie
du `.p8` : `v32lua tiny.p8`.

**Une liste de vérification pour le portage** d'une cartouche existante :

1. Compilez-la telle quelle. Lisez les avertissements : chaque appel à `pal`, `palt`,
   `clip`, `fillp` est listé une fois.
2. Cherchez les effets construits sur la palette (flashs, fondus, ombres, jour/nuit) :
   ils doivent être repensés. Souvent, un sprite pré-coloré ou un `rectfill` en
   surimpression fait l'affaire.
3. Cherchez les astuces construites sur la mémoire de l'écran (`peek` de 0x6000, copies
   de l'écran vers les sprites, `sset` suivi de `spr`) : lire et réécrire les ressources
   ne fonctionne pas.
4. Réglez `--rate` selon la taille que vous pouvez vous permettre, et testez le minutage
   de la boucle avec `stat(1)`.
5. Si la cartouche construit des chaînes à chaque trame, ajoutez `--gc arena` et une
   arène dans `_draw()`.
6. Décidez des commandes : O et X de PICO-8 sont A et B de la console.

---

← [A. API native](native-api.fr.md) · [Index](../README.fr.md) · [C. API TIC-80](tic80-api.fr.md) →
