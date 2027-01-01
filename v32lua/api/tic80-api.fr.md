[English](tic80-api.md) | [Español](tic80-api.es.md) | **Français**

# Référence de la couche TIC-80 et guide de portage

v32lua peut compiler des programmes **TIC-80** pour Vircon32. Comme pour la
[couche PICO-8](pico8-api.fr.md), rien n'est émulé : le Lua de la cartouche devient de
l'assembleur Vircon32, et une couche de fonctions à la manière de TIC-80 fait
correspondre l'écran de 240 x 136 de TIC-80, sa palette de 16 couleurs, sa planche de
sprites, sa carte, ses boutons et son son au GPU, au SPU et aux manettes de la console.
Cette page explique comment une cartouche y entre, ce que fait chaque fonction prise en
charge sur ce matériel et ce qu'elle coûte, comment le son est produit, le modèle de
mémoire, les options de compilation propres à TIC-80 (`--tic80-commit`, `--bdr-step`,
`--hook-fn`, `--skip-fn`), ce qui manque, et comment écrire de nouveaux programmes à la
manière de TIC-80.

Elle décrit v32lua `20270101-release`, vérifié par rapport aux sources du compilateur
(`src/intrinsics/tic80.c`, `src/intrinsics/core.c`, `src/runtime/tic80.s`,
`src/generator.c`) et au
[doc/TIC80.md](https://github.com/wedge1020/v32lua/blob/main/doc/TIC80.md) du projet amont.
La liste des fonctions ci-dessous vient des sources, parce que le document amont décrit
des comportements mais n'a pas de tableau complet des fonctions. L'API native se trouve
dans [native-api.md](native-api.fr.md) ; le matériel dans la
[référence](../../asmref.fr.md).

## Sommaire

- [Ce qu'est la couche](#ce-quest-la-couche)
- [Faire entrer une cartouche](#faire-entrer-une-cartouche)
- [Écran et palette](#écran-et-palette)
- [Points d'entrée](#points-dentrée)
- [Référence des fonctions](#référence-des-fonctions)
  - [Dessin](#dessin)
  - [Entrées](#entrées)
  - [Son](#son)
  - [Mémoire et sauvegardes](#mémoire-et-sauvegardes)
  - [Système](#système)
  - [Fonctions partagées avec l'API native](#fonctions-partagées-avec-lapi-native)
- [Synthèse sonore](#synthèse-sonore)
- [Modèle de mémoire, banques et sync](#modèle-de-mémoire-banques-et-sync)
- [RAM d'écran et BDR](#ram-décran-et-bdr)
- [Options de compilation pour les cartouches TIC-80](#options-de-compilation-pour-les-cartouches-tic-80)
- [Pause, réinitialisation et sortie](#pause-réinitialisation-et-sortie)
- [Performances](#performances)
- [Non pris en charge et différent](#non-pris-en-charge-et-différent)
- [Écrire du nouveau code à la manière de TIC-80 pour Vircon32](#écrire-du-nouveau-code-à-la-manière-de-tic-80-pour-vircon32)

## Ce qu'est la couche

```mermaid
flowchart LR
  A["game.lua ou game.tic"] --> B["v32lua"]
  B --> C["game.asm : votre code et<br/>l'environnement d'exécution de la couche"]
  B --> D["17 textures de planche de sprites<br/>une par couleur transparente"]
  B --> E["texture de formes<br/>cercles pré-dessinés"]
  B --> F["SFX et musique .vsnd<br/>synthétisés à la compilation"]
  C --> G["assemble + packrom"]
  D --> G
  E --> G
  F --> G
```

* **Les ressources TIC-80 sont figées à la compilation.** Tuiles, sprites, carte,
  drapeaux, palette, formes d'onde, SFX, motifs et pistes sont lus dans la cartouche ;
  les graphismes deviennent des textures, le son est *rendu* en son échantillonné par
  un portage du moteur sonore propre à TIC-80. Écrire dans la planche de sprites ou les
  registres du son à l'exécution ne change pas ce qu'on voit ou entend.
* **Une texture par couleur transparente.** Un `spr()` de TIC-80 peut déclarer
  transparente n'importe quelle couleur de la palette, et le mélange du GPU ne sait pas
  rendre une couleur transparente. La couche construit donc **17 copies de la planche
  de sprites** (couleurs 0 à 15 transparentes, et une entièrement opaque),
  `<out>_colorkey_N.vtex`, et `spr` choisit la texture d'après son argument de couleur
  transparente. C'est pourquoi le XML d'une cartouche TIC-80 liste dix-sept textures,
  et pourquoi une telle cartouche ne peut pas déclarer sa propre `--#texture`.
* **Le dessin, ce sont des commandes GPU.** Les formes sont des dessins d'un
  échantillon de couleur unie, les cercles sont pré-rendus, le texte est la police du
  BIOS agrandie. Il n'y a pas de tampon d'image que vous puissiez lire, sauf la
  [RAM d'écran](#ram-décran-et-bdr) émulée, facultative.

Une fonction que vous définissez vous-même (`function pal(...)`) remplace la fonction
intégrée de ce nom.

## Faire entrer une cartouche

| Entrée | Ce qui se passe |
|---|---|
| `v32lua game.lua` | Un projet TIC-80 en `.lua` : le code, plus les sections de style `-- <TILES>` ... `-- </TILES>` que TIC-80 ajoute à la fin (tuiles, sprites, carte, drapeaux, palette, formes d'onde, SFX, motifs, pistes). L'API est choisie automatiquement quand le fichier définit `TIC()`. |
| `v32lua game.tic` | Une cartouche binaire (**Lua seulement**) : lue morceau par morceau et transformée exactement en le texte que TIC-80 écrit pour un projet `.lua`, si bien que les deux se compilent en un même programme. Les cartouches enveloppées dans un PNG et les anciennes cartouches à code compressé sont refusées avec un message. Seule la banque 0 est lue pour le son. |
| `--#api "tic80"` ou `--api tic80` | Force la couche pour un fichier qui ne définit pas `TIC()` en début de ligne. |

`--title`, `--api` et `--rate` fonctionnent comme pour les cartouches PICO-8. Sans
`--title`, le titre est la métadonnée `-- title:` de la cartouche, précédée de
`[TIC80] `.

Les sections de la cartouche sont des commentaires Lua ordinaires (`-- 001:` + 64
chiffres hexadécimaux par tuile de 8 x 8, un chiffre par pixel ; la carte prend deux
chiffres hexadécimaux par cellule ; la palette est faite de 16 couleurs sous forme de
triplets `RRGGBB`). Une cartouche sans section `<PALETTE>` utilise la palette par
défaut de TIC-80 (Sweetie-16). Les banques 1 à 7 viennent de sections portant un
chiffre de banque (`-- <MAP1>` ...) ; voir [sync](#modèle-de-mémoire-banques-et-sync).

## Écran et palette

L'écran de 240 x 136 de TIC-80 est mis à l'échelle par **2,625** sur l'écran de
640 x 360 de Vircon32 (630 x 357 pixels). Le code de mise à l'échelle multiplie chaque
coordonnée par 2,625 et arrondit, sans décalage, si bien que l'image se place en haut
à gauche de l'écran et laisse une bande de 10 pixels à droite et 3 rangées en bas
(déduit des sources ; la documentation n'indique pas le placement). Un pixel TIC-80
est un bloc d'environ 2 ou 3 pixels d'écran.

TIC-80 dessine aux pixels entiers, et la couche aussi : `spr`, `pix`, `print`, `map`,
`rect` et les cercles **tronquent x et y vers zéro** (le comportement propre de
TIC-80) avant la mise à l'échelle. Un sprite à y = 112.6 est dessiné sur la rangée 112.
(Auparavant, les positions fractionnaires étaient arrondies *après* la mise à l'échelle
de 2,625x, et un sprite qui se posait au sol à 112.0 / 112.2 / 112.6 tremblotait d'une
rangée d'écran à la fois.) `line` garde des extrémités fractionnaires, comme celle de
TIC-80.

La palette a 16 entrées, prises dans la cartouche ; les couleurs sont des indices de 0
à 15 (`& 15`). Comme le GPU n'a pas de palette matérielle, un changement de palette à
l'exécution ne recolore que ce qui est dessiné ensuite, et jamais les pixels déjà à
l'écran.

## Points d'entrée

| Fonction | Signification |
|---|---|
| `TIC()` | **Obligatoire.** Appelée une fois par trame Vircon32 (60 par seconde, comme TIC-80). |
| `BOOT()` | Facultative. Appelée une fois au démarrage, avant le premier `TIC()`. |
| `BDR(row)` | Facultative. Fonction de rappel de palette par ligne de balayage, pour la [RAM d'écran](#ram-décran-et-bdr) seulement. |

`SCN`, `OVR` et `MENU` ne sont pas reconnues : si vous les définissez, ce sont des
fonctions ordinaires que rien n'appelle. Start (sur la première manette) met la
cartouche en pause, il n'est donc jamais vu par `btn()`.

## Référence des fonctions

Les arguments entre crochets sont facultatifs. Toutes les coordonnées sont en pixels
TIC-80.

### Dessin

| Fonction | Remarques et coût |
|---|---|
| `cls([c])` | Efface avec la couleur de palette `c` (0 par défaut). Un nombre de 0 à 15 (tout nombre inférieur à 2^24, pris `& 15`, littéral ou non) est cherché dans la palette de la cartouche ; une chaîne `"#RRGGBB"` ou `"0xRRGGBB"` est une couleur opaque (huit chiffres sont pris comme un mot de couleur brut) ; un nombre *littéral* de 2^24 ou plus est un mot brut `0xAABBGGRR`. Une variable contenant 8 atteignait autrefois le GPU sous forme de bits de float32 (du noir à 25 % d'alpha, mélangé à la trame précédente : une « traînée CRT ») ; `--allow-float-as-clearcolor` rétablit cela exprès. |
| `pix(x, y, color)` | **Écriture seulement** : règle un pixel ; la forme de lecture à deux arguments de TIC-80 n'est pas disponible (l'appel demande les trois arguments). |
| `line(x0, y0, x1, y1, color)` | Garde les extrémités fractionnaires. Les cinq arguments sont obligatoires. |
| `rect(x, y, w, h, color)` | Plein. **Notez la forme largeur/hauteur.** Un seul dessin mis à l'échelle d'un échantillon de couleur unie. Les arguments sont tronqués en entiers ; un `w` ou un `h` inférieur ou égal à 0 ne dessine rien. Un appel dont x, y, w, h sont des littéraux entiers et qui se trouve entièrement à l'écran est dessiné **en ligne** : le compilateur calcule l'échelle et la position et émet directement les écritures GPU, sans appel. |
| `rectb(x, y, w, h, color)` | Bordure ; quatre dessins d'échantillon. |
| `tri(x1, y1, x2, y2, x3, y3, color)` | Triangle plein selon la règle propre à TIC-80 (à l'intérieur quand les trois poids barycentriques sont tous positifs ou nuls, si bien que les deux sens de parcours fonctionnent et que les triangles dégénérés ne dessinent rien). En assembleur natif : trouve le segment de chaque rangée et le dessine en une seule copie d'échantillon, d'où **un dessin GPU et environ 100 cycles CPU par rangée**. |
| `circ(x, y, r, color)`, `circb(x, y, r, color)` | Les pixels propres à TIC-80 (son algorithme d'ellipse sur le carré englobant du cercle, vérifié pixel pour pixel). Chaque rayon jusqu'à 31 est pré-rendu dans une petite texture blanche (256 x 407, seulement dans les cartouches qui dessinent des cercles) et dessiné comme **une seule région zoomée** teintée par la couleur de multiplication : 180 cycles pour tout rayon jusqu'à 31, de 3 à 28 fois plus rapide que point par point. Les cercles plus grands sont dessinés à partir de l'algorithme, un rectangle par segment. |
| `spr(id, x, y [, colorkey [, scale [, flip [, rotate [, w [, h]]]]]])` | `colorkey` est un indice de palette à rendre transparent (omis : aucun). `scale` multiplie le 2,625x. Les retournements sont des échelles GPU négatives ; les rotations de 90 et 270 degrés utilisent `DrawRegionRotozoomed` ; les sprites à plusieurs tuiles choisissent leurs tuiles sources et leurs cellules exactement comme TIC-80 (les 16 combinaisons retournement x rotation, en 1 x 1 et 2 x 2, vérifiées pixel par pixel). |
| `map([x, y, w, h, sx, sy, colorkey, scale, remap])` | Tout est facultatif : les valeurs par défaut dessinent le premier écran (0, 0, 30, 17, 0, 0, pas de couleur transparente, 1). La fonction de rappel `remap` n'est **pas prise en charge** (un avertissement est donné et elle est ignorée). Dessine ses propres cellules sans appeler `spr` : texture, échelle et rangée réglées une seule fois, environ **30 cycles par cellule** (contre environ 240 auparavant), et les cellules montrant la tuile 0 sont sautées quand la tuile 0 est entièrement transparente avec la couleur transparente choisie. Environ 9 fois plus rapide que la version à un `spr` par cellule. |
| `print(text [, x [, y [, color [, fixed [, scale [, smallfont]]]]]])` | Par défaut x = 0, y = 0, color = 15. Les glyphes sont ceux de la police du BIOS, agrandis à une cellule de 6 x 6 (1,3125 x 0,984 fois `scale` ; la petite police 0,79 x 0,82), avec une avance de 6 pixels TIC-80 fois `scale` par caractère (4 pour la petite police). Renvoie la largeur, `#text * 6 * scale`. `fixed` est ignoré : la police de TIC-80 est proportionnelle, celle-ci à chasse fixe, donc centrer d'après la largeur renvoyée fonctionne, mais le texte est légèrement plus large que celui de TIC-80. L'argument de texte est obligatoire. |
| `trace(msg [, color])` | Évaluée et ignorée : renvoie `nil`. |

Les cercles et les rectangles sont **découpés à l'écran de 240 x 136** avant
d'atteindre le GPU, et ceux qui en sont entièrement hors ne sont pas dessinés. Cela
compte, parce que le GPU facture chaque dessin à sa taille entière mise à l'échelle,
sur un budget par trame de 9 écrans, qu'il soit à l'écran ou non, et saute
silencieusement tous les dessins suivants une fois le budget dépensé. L'écran titre
d'un jeu faisait défiler 294 cercles de nuages, la plupart hors de l'écran : 29 écrans
par trame, si bien que le titre et la sorcière, dessinés en dernier, n'apparaissaient
jamais ; découpés, ils coûtent 5,3. Un cercle qui franchit le bord gauche ou le bord
haut est rogné par pas entiers de 8 pixels (21 pixels d'écran) pour que ses pixels
restent sur la même grille.

Avec `--fast-circles` (ou l'indication), un cercle *plein* de rayon supérieur à 31 est
le disque de rayon 31 agrandi : un seul dessin au lieu d'environ 1,2 par unité de rayon
(de 2 893 à 200 cycles au rayon 40), au prix d'environ 1,5 % de ses pixels de bord qui
diffèrent. Les contours ne sont jamais approchés : agrandir un anneau l'épaissirait.

### Entrées

| Fonction | Remarques |
|---|---|
| `btn(id)` | Vrai tant que le bouton est maintenu. `id` est arrondi à l'entier inférieur et masqué à 0-31. |
| `btnp(id [, hold, period])` | Vrai à la trame de l'appui ; avec `hold` et `period` tous deux donnés et >= 0, il se répète une fois que le bouton est enfoncé depuis `hold` trames, toutes les `period` trames (`period` 0 : à chaque trame). **Pas de répétition automatique par défaut.** Suit le `core/io.c` de TIC-80. |
| `key([code])`, `keyp([code [, hold, period]])` | Un vrai clavier par l'intermédiaire d'un périphérique v32kbd (voir plus bas). `key()` et `key(0)` signifient « n'importe quelle touche ». |
| `mouse()` | Une vraie souris par l'intermédiaire d'un périphérique v32mouse (voir plus bas). |
| `kbd.*`, `mouse.*` | Texte tapé, événements, port, limites, vitesse : voir [native-api](native-api.fr.md#clavier-et-souris). |

**Identifiants des boutons.** `id // 8` est le joueur (manette 0-3) et `id % 8` le
bouton :

| `id % 8` | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|---|
| Bouton | Haut | Bas | Gauche | Droite | A | B | X | Y |

Ainsi, le joueur 1 utilise les identifiants 0 à 7, le joueur 2 les identifiants 8 à
15, et ainsi de suite. L'ordre de PICO-8 est différent (gauche, droite, haut, bas) :
ne mélangez donc pas les deux numérotations. Les boutons L, R et Start de Vircon32
n'ont pas d'identifiant TIC-80 (Start met en pause). Une manette au-delà de 3 donne
`false`.

> [!IMPORTANT]
> `key()`, `keyp()`, `mouse()` et `kbd.*` demandent un périphérique **v32io** : un
> clavier ou une souris USB déguisé en manette par l'adaptateur matériel v32io, ou un
> émulateur modifié. Sans lui, la cartouche se compile et tourne, mais aucune touche
> n'est enfoncée et le pointeur ne bouge jamais, si bien que les cartouches qui en ont
> besoin ne peuvent pas être jouées. L'installation est décrite dans
> [native-api](native-api.fr.md#clavier-et-souris).

**Clavier.** `key()`/`keyp()` lisent par défaut le port de manette 2 (le troisième
port, laissant 0 et 1 aux joueurs ; `--keyboard N`, `--#keyboard N`, `kbd.port(n)`).
Les codes sont ceux de TIC-80 (`tic.h`) : 1-26 A-Z, 27-36 0-9,
37-47 `` - = [ ] \ ; ' ` , . / ``, 48 espace, 49 tabulation, 50 retour, 51
retour arrière, 52 suppr, 58-61 haut/bas/gauche/droite, 62 verr. maj, 63 ctrl, 64
maj, 65 alt, 66 échap, 67-78 F1-F12, 79-94 le pavé numérique. Ctrl, maj et alt valent
pour les deux côtés. Les codes sans touche correspondante sur un périphérique v32kbd ne
sont jamais enfoncés : inser, page haut/bas, début, fin (53-57), + et * du pavé
numérique (89, 91) ; les autres touches du pavé numérique ne peuvent pas être
distinguées des touches principales (le 1 du pavé, code 80, est aussi la touche 1
principale). Les codes hors de 0-94 donnent `false` (TIC-80 s'arrête avec une erreur).
Le pilote de `TIC()` lit le périphérique à chaque trame, y compris les trames où une
cartouche saute ses propres appels à `key()`, puisque le périphérique doit être lu à
chaque trame.

**Souris.** `mouse()` renvoie `x, y, left, middle, right, scrollx,
scrolly` : le pointeur en pixels TIC-80 (partant de (120, 68), se déplaçant de 1 pixel
par pas, borné à 240 x 136), les boutons sous forme de booléens, le défilement
toujours à 0. Port 3 par défaut (`--mouse N`). Le mode souris relatif de TIC-80
(écriture à 0x7FC3F avec `poke`) n'est pas pris en charge.

### Son

| Fonction | Remarques |
|---|---|
| `sfx(id [, note [, duration [, channel [, volume [, speed]]]]])` | Joue le SFX `id` sur le canal SPU 4 + `channel` (canaux TIC-80 0 à 3). `note` est un nombre ou un **littéral de chaîne** comme `"C#4"` (un mauvais littéral est une erreur de compilation). `duration` est décompté en trames après chaque `TIC()` ; `volume` de 0 à 15. `sfx(-1, ..., channel)` arrête un canal. `speed` est ignoré. |
| `music([track [, frame [, row [, loop [, sustain]]]]])` | Joue sur le canal SPU 0, en commençant au décalage de la trame (*frame*) dans la piste plus la rangée ; `loop = false` désactive la boucle ; `music()` ou `music(-1)` arrête. `sustain` et les arguments de tempo/vitesse sont ignorés. |
| `play(sound [, channel [, volume [, speed]]])` | **Pas une fonction TIC-80.** Un ajout de v32lua : lance un son Vircon32 brut sur un canal (0 par défaut) avec un volume et une vitesse donnés, en contournant les données TIC-80. |

Les fonctions sonores sont décrites dans [Synthèse sonore](#synthèse-sonore), y compris
ce qui est rendu.

### Mémoire et sauvegardes

| Fonction | Remarques |
|---|---|
| `peek(addr)`, `peek1(addr)`, `peek2`, `peek4`, `poke(addr, v)`, `poke1`, `poke2`, `poke4` | Sur une RAM émulée de 96 Ko. `peek`/`poke` prennent un argument facultatif de largeur en bits comme dans TIC-80 (d'un à quatre arguments, selon l'appel). |
| `memcpy(dest, src, len)`, `memset(dest, v, len)` | Même RAM ; les écritures dans la RAM d'écran sont dessinées. |
| `pmem(index [, value])` | Les 256 emplacements persistants de 32 bits de TIC-80, sauvegardés sur la **carte mémoire**. Renvoie la valeur de l'emplacement (lors d'une écriture, la valeur *avant* l'écriture, comme le fait TIC-80) sous forme de nombre non signé ; les valeurs sont tronquées en entiers ; un indice hors de 0-255 donne `nil`. Sans carte, les emplacements vivent en RAM pour la session. Les versions antérieures gardaient un octet par emplacement au même endroit, donc leurs sauvegardes se relisent encore. |
| `fget(id, bit)`, `fset(id, bit, value)` | Drapeaux de sprites issus de `<FLAGS>` ; `fget` renvoie un **booléen** et `fset` en prend un. Les deux arguments de `fget` et les trois de `fset` sont obligatoires. |
| `mget(x, y)`, `mset(x, y, v)` | La carte ; `mset` borne `v` à 0-255 et ignore les écritures hors limites. Des vues en direct de la RAM. |
| `sync([mask [, bank [, tocart]]])` | Copie entre les banques 0 à 7 de la cartouche et la RAM ; voir [plus bas](#modèle-de-mémoire-banques-et-sync). |

### Système

| Fonction | Remarques |
|---|---|
| `time()` | **Millisecondes** depuis le démarrage de la cartouche, en flottant : `frames * 16.666667`. Continue de compter pendant la pause. |
| `reset()` | Redémarre la cartouche, comme celle de TIC-80. Voir [plus bas](#pause-réinitialisation-et-sortie). |
| `exit()` | S'arrête après la trame courante. Les arguments sont évalués et ignorés. |

### Fonctions partagées avec l'API native

Celles-ci fonctionnent sous la couche TIC-80 exactement comme dans
[native-api](native-api.fr.md) : `ioports.*`, `system.*`, `arena.*` (avec
`--gc arena`), `kbd.*` et `mouse.*`, les fonctions intégrées du langage, et les
bibliothèques `string`, `math` et `table`. Les `spr`, `btn`, `print`, `rect`, `rgba`,
`hex`, `music.*`, `sfx.*`, `memcard.*` et `tilemap.*` natifs **ne** fonctionnent
**pas** : les cinq premiers sont les fonctions propres à TIC-80 ou ne sont pas
déclarés, et les quatre derniers se compilent en recherches de table mortes (seul
`memcard[...]` est une erreur de compilation).

## Synthèse sonore

Le SPU de Vircon32 ne joue que du son échantillonné, donc les sections `<WAVES>`,
`<SFX>`, `<PATTERNS>` et `<TRACKS>` de la cartouche sont **rendues à la compilation**
(`src/tic80_audio.c`) par un portage du moteur sonore propre à TIC-80 :

* la machine d'enveloppes des SFX par tic (60 Hz) : enveloppes de volume, de forme
  d'onde, d'accord et de hauteur avec leurs boucles, la vitesse des SFX, les accords
  inversés, la hauteur 16x ;
* le séquenceur musical : tempo, vitesse et rangées par piste, note-off, et les
  commandes `M` (volume), `C` (accord), `J` (saut), `S` (glissando), `P` (hauteur
  fine), `V` (vibrato) et `D` (délai) ;
* la synthèse par registres : une forme d'onde de 32 pas sur 4 bits, avancée toutes les
  `CLOCKRATE*2/32/(2*freq) - 1` horloges (léger désaccord de TIC-80 compris), le canal
  de bruit LFSR pour les formes d'onde plates, la table des fréquences de notes de
  TIC-80, les volumes stéréo et un filtre passe-haut qui retire la composante continue.

**Ce qui est rendu est décidé par vos appels**, si bien qu'une cartouche ne paie que
pour le son qu'elle utilise :

| Appel dans le source | Rendu |
|---|---|
| `music(track, ...)` | La piste, ses quatre canaux mixés en stéréo, de la trame 0 jusqu'à ce que le séquenceur revienne à une trame/rangée déjà jouée (la fin, une trame vide, ou un saut `J`). Ce point devient le **point de boucle** du son, si bien que la piste boucle dans le matériel. Un numéro de piste *calculé* fait rendre **toutes** les pistes. |
| `sfx(id)`, `sfx(id, "C#4")`, `sfx(id, 49)` | Le SFX à sa propre note par défaut et à chaque note littérale trouvée dans un appel. |
| `sfx(id, expr)` | En plus, un rendu de référence par octave (en F#), joué à la vitesse SPU qui donne la hauteur demandée. |
| `sfx(expr, ...)` | **Tous** les SFX non silencieux. |

Un SFX TIC-80 joue jusqu'à ce que sa durée soit écoulée ou qu'il soit remplacé : chaque
rendu boucle donc sur la partie tenue du SFX ; si la partie tenue est silencieuse, le
son se termine simplement. Les jonctions de boucle sont fondues enchaînées. Les
programmes sans données sonores utilisent la banque de tons provisoires (huit tons
générés).

Fréquence d'échantillonnage : `--rate 11025|22050|44100` ou `--#rate` (22050 par
défaut, `V32LUA_DEFAULT_TIC80_RATE`), partagée avec la couche PICO-8. Une cartouche
avec trois pistes de 25 à 83 s et 29 rendus de SFX est arrivée à 16,5 Mo à 22050 Hz et
à environ la moitié à 11025.

**Différences avec TIC-80 :**

* un `sfx()` ne rend pas muet le canal correspondant de la musique, parce que la
  musique est pré-mixée ;
* une note calculée est jusqu'à une demi-octave de son rendu, si bien que son
  enveloppe défile jusqu'à 1,41x plus vite ou plus lentement ;
* l'argument de vitesse de `sfx()` et les arguments de tempo/vitesse/sustain de
  `music()` sont ignorés ; `music(track, frame, row)` démarre à partir de la piste
  rendue, si bien que les notes qui résonnent encore de la trame précédente
  s'entendent ;
* seule la banque 0 est lue.

**Le son qu'une cartouche produit à l'exécution.** Une cartouche qui remplit elle-même
la RAM des formes d'onde et des SFX (`poke`) n'a pas de données à rendre. Deux scripts
d'aide dans le dossier `tools/` du dépôt v32lua couvrent les cas habituels :

* `tic80_audio_snapshot.py cart.lua -o cart_audio.lua --call initFunction` exécute la
  cartouche sans affichage en appelant ses fonctions d'initialisation, relit la RAM des
  formes d'onde et des SFX, et écrit une copie avec les sections `<WAVES>` / `<SFX>`
  correspondantes, à compiler à la place.
* Une cartouche qui mixe sa musique en Lua dans un tampon PCM en RAM (une cartouche le
  fait à 7680 Hz) ne peut pas la diffuser en continu : le SPU ne joue que des
  échantillons intégrés à la cartouche, et le synthétiseur a besoin de plusieurs trames
  de CPU par trame de son. La musique est donc rendue hors ligne, un son par événement
  de démarrage : voir [`--hook-fn`](#--hook-fn-et---skip-fn).

Le son qu'une cartouche mixe elle-même dans un tampon en RAM ne *peut* pas être joué
autrement.

## Modèle de mémoire, banques et sync

`peek`/`poke` et `memcpy`/`memset` travaillent sur une **RAM émulée de 96 Ko**, créée
à la première utilisation, qui contient la palette, les tuiles, les sprites et la carte
de la cartouche. La carte (0x8000), les manettes (0xFF80) et les drapeaux des sprites
(0x14404) sont des **vues en direct** de `mget`/`mset`, `btn` et `fget`/`fset` ; le
reste est un simple stockage. Écrire dans la palette, les tuiles ou les registres du son
ne change rien de ce qu'on voit ou entend (les sprites sont figés), sauf pour la
[RAM d'écran](#ram-décran-et-bdr).

`sync(mask, bank, tocart)` copie entre les banques 0 à 7 de la cartouche et la RAM.
Bits du masque : 1 tuiles, 2 sprites, 4 carte, 32 palette, 64 drapeaux (0 = tout ;
8 sfx et 16 musique sont ignorés). `tocart` faux : de la banque vers la RAM ; vrai : de
la RAM vers la banque. Les banques 1 à 7 viennent des sections `-- <MAP1>` ...
`-- <MAP7>` de la cartouche (de même pour TILES, SPRITES, FLAGS, PALETTE avec un
chiffre de banque ; un `.tic` les transporte comme morceaux de banque > 0) ; la banque 0
contient les données propres de la cartouche, et une banque que la cartouche n'a pas se
lit comme des zéros (la palette n'est pas modifiée). **Seule la RAM change** : `spr()`
dessine toujours la planche construite à partir de la banque 0 à la compilation, si bien
que les banques de tuiles et de sprites servent à `peek`, pas au dessin. Les sections en
banques ne coûtent de la ROM que si le programme appelle `sync`.

Les chaînes se terminent au premier mot nul, donc un octet NUL (`string.char(0)`) est
stocké comme le mot 256 : `#s`, `string.sub`, `..` et `table.concat` le conservent,
`string.byte` le relit comme 0, `print` le dessine comme une espace ; une séquence
d'échappement `\0` dans un littéral n'est pas prise en charge.

## RAM d'écran et BDR

La RAM 0x0000-0x3FBF est l'écran à 4 bits par pixel (le quartet de poids faible est le
pixel de gauche, 120 octets par rangée). `poke`, `memset` et `memcpy` qui y écrivent
**dessinent immédiatement**, par segments d'une seule couleur, teintés d'après la
palette en RAM à 0x3FC0 (3 octets par couleur) ; `cls(c)` la remplit aussi (une fois
que la cartouche y a écrit). Les appels de dessin (`spr`, `rect`, `print` ...) n'y
écrivent **pas**, elle ne contient donc que ce que la cartouche y a mis, et un
changement de palette ne recolore pas les pixels déjà dessinés : redessinez la trame
(c'est ce que font les cartouches qui réalisent des fondus en écrivant dans la palette).

Si la cartouche définit `BDR`, le moteur de rendu de la RAM d'écran appelle `BDR(row)`
avant chaque rangée d'écran qu'il dessine (`row = y + 4`), et les octets de palette
qu'elle écrit s'appliquent à cette rangée et aux suivantes : l'astuce du dégradé de ciel
/ des barres raster, **à condition que l'image soit dessinée depuis la RAM d'écran**.
`spr`, `rect`, `print` et les autres appels ne sont pas synchronisés sur les lignes de
balayage ici ; ils utilisent la palette telle qu'elle est au moment de l'appel, donc
BDR ne les teinte pas.

Une `BDR` en Lua est lente (un appel par rangée, 136 pour un redessin complet).
`--bdr-step N` (ou `--#bdr-step N`) ne l'appelle que toutes les N rangées, la palette
qu'elle a réglée valant pour les rangées intermédiaires. 1 par défaut (chaque rangée).

## Options de compilation pour les cartouches TIC-80

| Option | Indication | Effet |
|---|---|---|
| `--rate N` | `--#rate N` | Fréquence d'échantillonnage du son synthétisé. |
| `--fast-circles` | `--#fast-circles` | Grands cercles pleins sous forme d'un disque mis à l'échelle. |
| `--allow-float-as-clearcolor` | même nom | `cls(variable)` garde les bits du float32 (effacement translucide = flou de mouvement). |
| `--tic80-commit` | aucune | Met le dessin en file d'attente et le rejoue d'un seul coup ; voir plus bas. |
| `--bdr-step N` | `--#bdr-step N` | `BDR` toutes les N rangées. |
| `--skip-fn a,b` | `--#skip-fn a, b` | Compile les fonctions nommées avec un corps vide. |
| `--hook-fn FN=HOOK` | `--#hook-fn FN=HOOK` | Exécute `HOOK` à la place de `FN` quand il renvoie vrai. |
| `--keyboard N`, `--mouse N` | indications | Ports de manette v32io. |

### Scintillement et `--tic80-commit`

Le GPU dessine directement dans l'image affichée. Un `TIC()` qui prend plus d'une trame
matérielle (une carte lourde, beaucoup de sprites) montre l'écran effacé ou à moitié
dessiné entre son début et sa fin, ce qui ressemble à du scintillement. Avec
`--tic80-commit`, les appels de dessin (`cls`, `rect`, `rectb`, `circ`, `circb`,
`line`, `tri`, `pix`, `spr`, `map`, `print`) ne dessinent pas pendant l'exécution de
`TIC()` : chacun copie ses arguments dans une **liste d'affichage**. Quand `TIC()` rend
la main, la liste est rejouée d'un seul coup, immédiatement si le reste de la trame
matérielle peut la contenir (jugé d'après le coût du dernier rejeu plus 1/8), sinon au
début de la trame suivante, si bien que la trame complète précédente reste à l'écran
jusqu'à ce que la nouvelle soit prête. `print()` renvoie toujours sa largeur.

| Aspect | Détail |
|---|---|
| Coût | Environ 6 mots de RAM par appel mis en file (une liste de 16K mots ; une liste pleine est rejouée et la file continue) plus une copie supplémentaire des arguments de chaque appel. Un rejeu d'environ 1 600 appels (l'écran de combat d'une cartouche) prend environ 145 000 cycles. |
| Ordre | Préservé : tout ce qui pourrait voir ou modifier ce qu'un appel en file lit rejoue d'abord la file : `peek`/`poke`/`memcpy`/`memset` avec une adresse inférieure à 0x10000, `mset`, `fset`, `sync`, et `cls()` avec une couleur brute. |
| Exception | Un appel fait par l'intermédiaire d'une *valeur de fonction* (`local r = rect; r(...)`) n'est pas mis en file et dessine immédiatement. |
| Pas pour | Les cartouches qui relisent l'écran pendant qu'elles dessinent (un `peek` de la RAM d'écran rejoue d'abord la file, ce qui sacrifie l'atomicité de la trame). |

C'est désactivé par défaut : essayez-le sur une cartouche qui scintille. Avec
`--gc arena`, un `print()` mis en file fait toujours référence à sa chaîne, donc libérer
une arène *à l'intérieur* de `TIC()` libère des chaînes avant qu'elles soient
dessinées ; libérez plutôt la marque de la trame **précédente** au début du `TIC()`
suivant :

```lua
--#gc arena
local frame_mark
function TIC()
  if frame_mark then arena.release(frame_mark) end
  frame_mark = arena.mark()
  cls(0)
  print("t=" .. time(), 4, 4)
end
```

### `--hook-fn` et `--skip-fn`

Les deux réécrivent *votre* programme sans modifier le fichier source : utile quand le
programme n'a pas été écrit pour cette console.

* **`--skip-fn name1,name2`** compile les fonctions nommées avec un corps vide. Elles
  existent toujours et renvoient `nil`. Utilisez-le pour un travail que la console ne
  peut pas montrer : un synthétiseur logiciel qui écrit du PCM dans une RAM que rien ne
  joue.
* **`--hook-fn FN=HOOK`** (répétable, séparé par des virgules) place
  `if HOOK(<FN's parameters>) then return end` au début du corps de `FN`. Le point
  d'accroche est une fonction ordinaire du programme ; il voit chaque appel et peut le
  traiter *à la place* du code propre de `FN` en renvoyant `true`. Fonctionne pour
  n'importe quelle fonction (`Obj.method` aussi). Le script fourni
  `tools/tic80_pcm_capture.py` s'en sert pour remplacer un moteur musical mixé en Lua par
  du son pré-rendu : pour chaque événement de démarrage (un appel de la fonction
  musicale avec des arguments littéraux), il compile la cartouche avec un pilote,
  l'exécute sans affichage, enregistre chaque échantillon que le mixeur laisse dans le
  tampon PCM, et écrit `<stem>_pcm_NN.vsnd`, un fragment `--#sound` / `--#hook-fn` et un
  `_pcm_main.lua` qui inclut la cartouche puis les points d'accroche. À l'exécution, un
  appel de la fonction musicale joue son son sur les canaux SPU 8 à 11 (sfx 12 à 15 ;
  les canaux 0 et 4 à 7 restent à la couche TIC-80), le mixeur est remplacé par un tic
  qui déclenche les appels de suivi enregistrés à la même position, et un appel fait par
  le jeu fait disparaître en fondu la musique qui jouait, sur `--fade` secondes.
  Limites : les appels de suivi sont placés à la trame de 128 échantillons la plus
  proche ; un effet du mixeur qui réagit à l'état du jeu (baisser la musique pendant une
  explosion) n'est pas reproduit ; les sons sont stockés à `--upsample` fois la
  fréquence de la cartouche (2 par défaut) ; et la taille est d'environ 4 octets par
  échantillon stocké (les 12 chansons et 3 ambiances d'une cartouche : 56 Mo).

Un troisième outil, `tools/tic80_unload.py`, déballe les cartouches qui empaquettent
leur code dans la mémoire de la cartouche et l'exécutent avec `assert(load(...))()` ;
compilez plutôt le fichier déballé.

## Pause, réinitialisation et sortie

* **Pause.** Start met en pause : `TIC()` s'arrête, tous les canaux du SPU se mettent
  en pause, une trame assombrie est dessinée avec « - PAUSED - », et un nouvel appui sur
  Start reprend. `time()` continue de compter.
* **`reset()`** redémarre la cartouche. Le matériel revient à ses valeurs par défaut
  (texture -1, région 0, son -1, canal 0, manette 0, tous les sons arrêtés, couleur de
  multiplication blanche, mélange alpha, écran effacé en noir), et après la trame
  suivante, la cartouche redémarre à partir de sa première instruction avec une pile
  neuve. Les globales, le tas et l'état de la couche sont recréés par le propre code de
  démarrage de la cartouche ; les valeurs de `pmem` sur la carte mémoire survivent (sans
  carte, elles vivent en RAM et repartent de zéro).
* **`exit()`** demande un arrêt : le `TIC()` courant s'exécute jusqu'à sa fin, la trame
  est affichée, et le programme s'arrête (`HLT`) avec cette trame à l'écran, puisque
  Vircon32 n'a pas de console vers laquelle revenir.

## Performances

* **Chaque appel est une routine d'exécution**, sauf mention contraire (`rect` en ligne
  avec des arguments littéraux). Les cas courants et bon marché : les cercles jusqu'au
  rayon 31 (un dessin, 180 cycles), `map` (environ 30 cycles par cellule, avec saut de
  la tuile 0), les triangles (environ 100 cycles par rangée).
* **Le budget du GPU** (9 écrans par trame) est dépensé pour ce que vous demandez, pas
  pour ce qui est visible : les formes découpées ne coûtent que leur partie visible,
  mais un grand sprite agrandi coûte sa taille agrandie complète.
* **Les contours des grands cercles ne sont pas gratuits :** `circb` et `rectb`
  dessinent plusieurs quadrilatères GPU, donc une cartouche qui dessine beaucoup de
  grands contours à chaque trame tourne en dessous de sa pleine vitesse (la feuille de
  route amont le mentionne).
* **Une `BDR` en Lua** coûte un appel par rangée ; utilisez `--bdr-step`.
* **Le scintillement** est un problème de durée de trame ; essayez `--tic80-commit`.
* **Pas de ramasse-miettes par défaut.** `print("t=" .. t)` à chaque trame alloue ;
  utilisez `--gc arena`, ou le ramasse-miettes de `--gc marksweep`, qui ne demande
  aucune modification de la cartouche (voir le [chapitre 13](../13-memory-and-arenas.fr.md)).

## Non pris en charge et différent

| Fonctionnalité | État |
|---|---|
| `clip`, `font`, `elli`, `ellib`, `trib`, `textri`, `vbank`, `pal`, `tstamp`, `fft`, `ffts` | **Non déclarées** (erreur de compilation). Définissez les vôtres si la cartouche a besoin d'un substitut. |
| `trace` | Acceptée, ne fait rien. |
| Fonctions de rappel `SCN`, `OVR`, `MENU` | Pas appelées. |
| Fonction de rappel `remap` de `map()` | Ignorée avec un avertissement. |
| Forme de lecture `pix(x, y)` | Non disponible. |
| Écritures dans les registres de palette/sprites/son | Stockées en RAM, aucun effet visible ni audible (sauf la RAM d'écran). |
| Vitesse de `sfx`, tempo/vitesse/sustain de `music` | Ignorés. |
| Banques autres que 0 pour le son et le dessin | `sync` ne les déplace qu'en RAM. |
| Mode souris relatif (0x7FC3F) | Non. |
| Langages de script autres que Lua dans les cartouches `.tic` | Non (Lua seulement). |
| Police proportionnelle (`fixed` de `print`) | Toujours à chasse fixe. |
| Scripts utilisant `pcall`, `error`, `select`, `next`, les coroutines | Non déclarés ou absents, comme dans l'API native. |

La feuille de route du README amont mentionne encore `tri`/`trib` et `elli`/`ellib`
comme non implémentées. D'après les sources, **`tri` est implémentée** (une routine en
assembleur natif) ; les trois autres ne le sont pas.

## Écrire du nouveau code à la manière de TIC-80 pour Vircon32

Un simple `.lua` avec la métadonnée `-- title:` et une fonction `TIC()` est un programme
TIC-80 avec une planche de sprites vide ; placez des sections `-- <TILES>`, `-- <MAP>`
et `-- <PALETTE>` à la fin pour les graphismes. La structure que connaissent les
utilisateurs de TIC-80 (`BOOT`, `TIC`, `pmem`, `btn`) se transpose telle quelle, avec
un minutage à 60 Hz offert.

[`examples/api-tic80/bounce.lua`](../examples/api-tic80/bounce.lua) est un programme
complet :

```lua
-- title:  TIC-80 style bounce
-- author: v32lua docs
-- script: lua
--#api "tic80"
-- Pas de sections de sprites ni de son dans ce fichier, donc la planche de sprites est vide
-- et sfx() utilise la banque de tons provisoires.  Compilez : v32lua bounce.lua

local x, y = 120, 68
local best = 0

function BOOT()
  best = pmem(0)                       -- sauvegardé sur la carte mémoire
end

function TIC()
  if btn(2) then x = x - 1 end         -- gauche  (0 haut, 1 bas, 2 gauche, 3 droite)
  if btn(3) then x = x + 1 end
  if btn(0) then y = y - 1 end
  if btn(1) then y = y + 1 end
  if btnp(4, 30, 6) then sfx(0) end    -- A, avec répétition automatique

  local t = time() // 1000             -- time() est en millisecondes
  if t > best then best = t pmem(0, best) end

  cls(0)
  rect(0, 128, 240, 8, 5)
  rectb(1, 1, 238, 134, 12)
  circ(x, y, 6, 9)
  circb(x, y, 8, 10)
  line(x, y, 120, 68, 2)
  print("t=" .. t .. " best=" .. best, 4, 4, 15)
end
```

Compilez-le et remarquez que le XML liste dix-sept textures de planche de sprites, une
texture de formes et huit sons provisoires :

```sh
v32lua -o obj/bounce.asm bounce.lua
```

[`examples/api-tic80/sprite.lua`](../examples/api-tic80/sprite.lua) ajoute les sections
de cartouche : une tuile de 8 x 8 définie par 64 chiffres hexadécimaux, une carte d'une
rangée et la palette par défaut, dessinées avec `spr` (avec une couleur transparente,
agrandi et retourné) et `map`. Compilez-le depuis le même dossier.

**Une liste de vérification pour le portage** d'une cartouche existante :

1. Compilez-la. Une fonction non déclarée (`clip`, `font`, `elli`, ...) arrête la
   compilation : ajoutez un substitut ou supprimez l'appel.
2. Vérifiez les entrées. Tout ce qui a besoin d'un clavier ou d'une souris a besoin de
   v32io ; faites correspondre le reste à Haut/Bas/Gauche/Droite/A/B/X/Y seulement.
3. Si la cartouche écrit son propre son en RAM, utilisez `tic80_audio_snapshot.py`
   (à l'initialisation) ou `tic80_pcm_capture.py` (un moteur mixé en Lua) ; voir
   [plus haut](#synthèse-sonore).
4. Si l'écran scintille, essayez `--tic80-commit`. Si un écran titre est lent, comptez
   les cercles et les grands contours.
5. S'il utilise `BDR`, vérifiez si l'image est dessinée depuis la RAM d'écran ; sinon,
   BDR ne la teintera pas.
6. Choisissez `--rate` selon la taille que vous pouvez vous permettre.

---

← [B. API PICO-8](pico8-api.fr.md) · [Index](../README.fr.md)
