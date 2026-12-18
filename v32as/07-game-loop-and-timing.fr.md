[English](07-game-loop-and-timing.md) | [Español](07-game-loop-and-timing.es.md) | **Français**

# 7. Boucle de jeu et gestion du temps

Un jeu Vircon32 est une boucle qui fait une quantité de travail bornée, puis dit « j'ai fini
pour cette trame » avec une seule instruction, `wait`. Tout ce qui concerne le temps en découle :
la console a une horloge fixe, des budgets fixes et pas de *delta time*. Ce chapitre explique le
modèle de trame, le squelette d'une boucle principale en assembleur, comment découper une trame en
mise à jour et dessin, comment construire des **machines à états** avec une table de sauts, comment
mesurer ce que coûte une trame avec le compteur de cycles de la console elle-même, comment compter
le temps en trames, et comment se comporte le générateur de nombres aléatoires et comment
l'initialiser.

Il vous faut le [chapitre 4](04-assembly-essentials.fr.md) (registres, `call`/`ret`, la pile) et le
[chapitre 6](06-preprocessor-and-macros.fr.md) (les macros et la bibliothèque d'exemple). La version
Lua de ce chapitre est le [chapitre 6 de v32lua](../v32lua/06-game-loop-and-timing.fr.md) ; la
comparaison est instructive, car là-bas le compilateur écrit la boucle de `wait` pour vous, alors
qu'ici c'est vous qui l'écrivez. Les programmes sont dans [`examples/ch07-loop/`](examples/ch07-loop/) :
`dodge.asm` (un jeu complet), `measure.asm` (un compteur de cycles), `rng.asm` et `overrun.asm`.

## Sommaire

- [Le modèle de trame](#le-modèle-de-trame)
- [La boucle principale](#la-boucle-principale)
- [Machines à états](#machines-à-états)
- [Minuteries et compteur de trames](#minuteries-et-compteur-de-trames)
- [Le budget de cycles](#le-budget-de-cycles)
- [Nombres aléatoires](#nombres-aléatoires)
- [Assembler le tout](#assembler-le-tout)

## Le modèle de trame

La console exécute une **trame** à la fois, 60 par seconde. Une trame a trois phases (les règles
exactes sont dans [How a frame runs](../asmref.fr.md#déroulement-dune-trame)) :

1. **Début de trame.** Le compteur de trames avance, le compteur de cycles est remis à 0, le budget
   de pixels du GPU est rechargé, le SPU produit l'audio de cette trame à partir des commandes que vous
   avez données à la précédente, et les manettes sont verrouillées (ce que vous lisez ne change pas
   pendant la trame).
2. **Votre code s'exécute**, une instruction par cycle, jusqu'à ce qu'il exécute `wait` (ou `hlt`) ou
   qu'il ait utilisé les 250 000 cycles de la trame.
3. **Fin de trame.** La trame suivante commence.

```mermaid
sequenceDiagram
    participant H as Console (début de trame)
    participant C as Votre code (CPU)
    participant G as GPU
    participant S as SPU
    H->>H: TIM_FrameCounter + 1, TIM_CycleCounter = 0
    H->>G: recharge le budget de pixels (2 073 600)
    H->>S: mixe l'audio de cette trame
    H->>C: manettes verrouillées, exécution
    C->>C: in INP_..., mise à jour de l'état du jeu
    C->>G: out GPU_..., effacer, dessiner (chaque dessin dépense des pixels)
    C->>S: out SPU_... (entendu à partir de la trame SUIVANTE)
    C->>H: wait (le reste de la trame est sauté)
    Note over H,C: la trame suivante commence
```

Les budgets ([System Quick Reference](../asmref.fr.md#aide-mémoire-du-système)) :

| Budget | Par trame | Par seconde |
|---|---|---|
| Cycles CPU | 250 000 | 15 000 000 |
| Pixels GPU | 9 x 640 x 360 = 2 073 600 | environ 124 millions |
| Échantillons audio par canal | 735 | 44 100 |

Deux conséquences façonnent chaque jeu :

* **Une trame qui finit en avance attend.** `wait` rend le reste de la trame ; la trame suivante ne
  commence pas plus tôt et n'est pas plus longue. C'est ce qui cale le jeu à 60 images par seconde. Un
  programme qui n'a besoin que d'un dixième du budget tourne quand même à exactement 60 images par
  seconde, avec 90 % du processeur endormi.
* **Une trame qui déborde ralentit.** Plus de 250 000 cycles entre deux `wait` et le processeur est
  interrompu à la limite de la trame ; son travail **continue dans la trame suivante**. Il n'y a ni
  saut de trames ni rattrapage : le jeu tourne simplement à demi-vitesse (ou au tiers...). La section
  suivante le mesure.

Chaque instruction coûte un cycle (et chaque mot que copient `movs` ou `sets` coûte un cycle) ; les
cycles sont donc simplement *les instructions exécutées*. Le budget est généreux : quelques milliers
d'instructions simples par trame, à comparer avec un jeu Lua qui brûle 10 à 20 instructions par
instruction Lua.

> [!NOTE]
> L'entrée est **verrouillée** une fois par trame ; lire un bouton deux fois dans une trame donne donc
> la même valeur ; les commandes de son et de dessin sont vues comme un seul lot. Vous n'avez jamais
> besoin de vous synchroniser avec quoi que ce soit : faites votre travail, puis `wait`.

## La boucle principale

Le processeur démarre au premier mot de la cartouche ([chapitre 6](06-preprocessor-and-macros.fr.md#inclure-en-haut-inclure-à-la-fin)) ;
le programme consiste donc à : tout préparer une fois, puis boucler. Le squelette, tiré de `dodge.asm` :

```asm
_main:
    ...                                 ; préparation unique : variables, réserves, premier état
_frame:
    ; ----- mise à jour : lire l'entrée, déplacer les choses, décider de ce qui arrive --
    ...
    ; ----- dessin : tout ce que voit le joueur ---------------------------------------
    CLEAR COLOR_DARKBLUE
    ...
    wait                                ; le reste de la trame est rendu
    jmp   _frame
```

Quatre règles, chacune dictée par le matériel :

1. **Exactement un `wait` par tour de boucle, et tous les chemins y mènent.** Oubliez-le et le
   programme fonce dans la boucle et se fait interrompre à 250 000 cycles ; le jeu tourne alors à
   un rythme imprévisible et, comme la coupure peut tomber au milieu du dessin, il peut afficher une
   image à moitié dessinée. Il n'y a aucun avertissement : le processeur ne sait pas que c'est un jeu.
2. **D'abord la mise à jour, ensuite le dessin.** Les deux lisent les mêmes variables d'état ; les
   garder séparées signifie que vous pouvez sauter le dessin (une pause, une transition) sans perturber
   la logique, et que le code de dessin ne modifie jamais le jeu.
3. **Effacer, puis dessiner, à chaque trame** (ou ne pas le faire, délibérément : des traînées, ou un
   effacement translucide pour un flou de mouvement). L'écran n'est pas effacé pour vous. Un effacement
   coûte la moitié d'un écran du budget de pixels, voir le [chapitre 8](08-graphics.fr.md#le-budget-de-pixels).
4. **Faites tout votre travail entre deux `wait`.** Tout ce que vous laissez inachevé est fait à la
   trame suivante, en retard : son et dessin compris.

Deux idiomes pour faire une pause : `WAIT_FRAMES n` de `v32as.inc` (n `wait` d'affilée, pour un délai
bloquant comme un écran de titre) et un compteur en RAM décrémenté une fois par trame (une minuterie
pendant laquelle la boucle continue de dessiner).

> [!WARNING]
> Un `wait` dans une routine termine *toute* la trame, d'où qu'elle soit appelée. C'est utile (une
> routine bloquante `_wait_seconds` qui boucle sur `wait`), mais retenez que rien n'est dessiné ni mis
> à jour pendant que vous y êtes, sauf si la routine le fait.

## Machines à états

Un jeu a des écrans : titre, jeu, pause, fin de partie. La structure standard est une **machine à
états** : une variable en RAM indique sur quel écran vous êtes, et chaque état a une routine de mise à
jour et une routine de dessin. L'assembleur n'a pas de `switch`, mais il a mieux pour cela : une
**table de sauts**. `dodge.asm` a quatre états :

```asm
; les états : le numéro est la position dans les tables de sauts
%define STATE_TITLE   0
%define STATE_PLAY    1
%define STATE_OVER    2
%define STATE_PAUSE   3
...
_update_table:
    pointer _update_title, _update_play, _update_over, _update_pause
_draw_table:
    pointer _draw_title, _draw_play, _draw_over, _draw_pause
```

`pointer` est une directive de données : un mot par étiquette, qui contient l'**adresse** de
l'étiquette. La table est une donnée en lecture seule dans la ROM, et `[table + state]` est l'adresse
de la routine de cet état. La répartition dans la boucle de trame :

```asm
_frame:
    mov   R0, [STATE]
    mov   R1, _update_table
    iadd  R0, R1                        ; R0 = adresse de l'entrée de la table
    mov   R0, [R0]                      ; R0 = l'adresse de la routine
    call  R0                            ; un appel indirect via un registre
    ...
```

Pourquoi trois instructions de calcul d'adresse et pas un seul `mov` ? Un opérande mémoire est
`[register]`, `[register + integer]` ou `[label]` : il ne peut pas additionner une étiquette et un
registre (voir les [formes d'opérandes](../asmref.fr.md#taille-des-instructions-et-formes-dopérandes)). L'adresse de
la table va donc dans un registre et on lui ajoute le numéro d'état. Pour la même raison,
`iadd R0, _update_table` est refusé (l'immédiat de `iadd` doit être un entier, pas une étiquette) :
chargez d'abord l'étiquette avec `mov`.

> [!NOTE]
> `call R0` et `jmp R0` s'assemblent tous les deux : l'opérande de `call` et de `jmp` est « un registre
> ou une adresse » (vérifié avec v32as). Un `call` via un registre revient à l'instruction suivante comme
> d'habitude ; `jmp R0` est la forme à utiliser pour un transfert sans retour, un « appel terminal »
> (*tail call*) vers l'état suivant. Il n'existe pas de forme `call [R0]`.

Une transition, c'est une seule affectation, `mov [STATE], R0` avec le numéro du nouvel état. Les
règles qui évitent les ennuis à une machine à états :

* **Réinitialisez le monde quand vous entrez dans un état, pas quand vous en sortez.** La routine
  `_start_game` de `dodge.asm` vide la réserve, remet à zéro le score et les minuteries, et initialise
  le générateur aléatoire, puis passe à `STATE_PLAY`. Tous les chemins vers le jeu (depuis le titre,
  après une fin de partie) passent par elle ; ils commencent donc tous de la même manière.
* **Gardez la routine de dessin sans effets de bord**, pour que `_draw_over` puisse appeler `_draw_play`
  afin de peindre le terrain de jeu figé derrière son message. `_draw_pause` fait de même.
* **Un numéro d'état hors limites saute à travers ce qui suit la table.** Un mauvais numéro, c'est un
  plantage. Gardez les `%define` à côté de la table, dans le même ordre (un commentaire sur la table qui
  le dit ne coûte rien), ou faites construire les deux par une macro à partir d'une seule liste.
* **Pour deux ou trois états, une chaîne de comparaisons fait aussi bien l'affaire** (`ieq R0, 1` /
  `jt` ...). La table l'emporte à partir d'environ quatre états, et quand on veut pouvoir ajouter des
  états sans modifier le code de répartition.

## Minuteries et compteur de trames

Le temps, ce sont des **trames**. Exprimez les vitesses en unités par trame (`PLAYER_SPEED` vaut 5 pixels
par trame, donc 300 pixels par seconde) et les durées en nombres de trames (3 secondes, c'est 180). Il n'y
a pas de *delta time*, et il n'en faut pas : chaque trame dure 1/60 s.

Deux façons de compter :

* **Votre propre compteur**, une variable en RAM que vous incrémentez tant que l'état s'exécute. `FRAME`
  dans `dodge.asm` compte les trames passées *à jouer* ; il s'arrête quand le jeu est en pause, et
  `FRAME / 60` donne les secondes de survie (`idiv R2, 60`). C'est aussi la bonne conception pour un temps
  de recharge : mettez `COOLDOWN` à 15 quand l'arme tire, décrémentez-le à chaque trame, tirez à nouveau
  quand il atteint 0.
* **Le compteur matériel**, `in R0, TIM_FrameCounter` : les trames depuis la mise sous tension, toujours en
  marche (il ne se met **pas** en pause avec votre jeu et il ne commence pas à 0 quand votre code
  commence : le BIOS s'exécute d'abord, une cartouche dans v32sim démarre vers la trame 250). Utilisez-le
  pour les horloges d'animation (`TIM_FrameCounter / 8 mod 4` donne une animation à quatre images à 7,5
  étapes par seconde), et pour les *différences* (« combien de trames se sont écoulées depuis que je l'ai
  noté »). La première trame d'exécution lit 1.

« Toutes les N trames », c'est un modulo : `imod R0, R1` laisse 0 à chaque N-ième trame. Dans
`_update_play` :

```asm
    mov   R0, [FRAME]
    INC   R0
    mov   [FRAME], R0
    ; une minuterie par modulo : faire apparaître un bloc toutes les SPAWN_EVERY trames
    mov   R1, [SPAWN_EVERY]
    imod  R0, R1
    jt    R0, _up_no_spawn              ; le reste n'est pas 0 : pas à cette trame
    call  _spawn_block
    ; accélération : toutes les 300 trames (5 s), raccourcir l'intervalle, jusqu'à 12
    mov   R0, [FRAME]
    imod  R0, 300
    jt    R0, _up_no_spawn
    mov   R0, [SPAWN_EVERY]
    isub  R0, 4
    imax  R0, 12
    mov   [SPAWN_EVERY], R0
_up_no_spawn:
```

`imod` et `idiv` sont les instructions les plus chères que vous utiliserez souvent (elles prennent quand
même un seul cycle sur ce processeur ; le coût est dans la taille du code et dans la réflexion). Les
ports de date et d'heure (`TIM_CurrentDate`, `TIM_CurrentTime`, voir [asmref](../asmref.fr.md#time)) sont
l'horloge murale, seulement pour des choses comme une fonctionnalité quotidienne ou une graine ; le temps
du jeu, ce sont les trames.

## Le budget de cycles

Vircon32 vous donne deux compteurs exacts. Celui du processeur est `TIM_CycleCounter` : les cycles
écoulés **dans la trame courante**. Le lire coûte un `in`, et la première instruction d'une trame lit 1.

```asm
    in    R10, TIM_CycleCounter
    ...                                 ; le code à mesurer
    in    R9, TIM_CycleCounter
    isub  R9, R10                       ; = le coût + 1 : le second `in` est lui-même un cycle
```

`examples/ch07-loop/measure.asm` enveloppe cela dans deux macros, `TIME_BEGIN` et `TIME_END slot`, exécute
quelques opérations, range les résultats en RAM et les affiche (R10 et R9 sont les registres de travail
des macros ; le `slot` est l'indice en RAM, construit avec `%eval` parce qu'un opérande mémoire ne sait pas
calculer). Les résultats, en cycles :

![le compteur de cycles](images/ch07-cycles.png)

| Test | Cycles | Pourquoi |
|---|---|---|
| rien entre les deux lectures | 0 | le surcoût propre au compteur s'annule |
| `CLEAR COLOR_BLACK` (macro) | 3 | `mov` + 2 x `out` |
| `DEFINE_REGION` avec 7 valeurs (macro) | 14 | 7 x (`mov` + `out`) |
| `_fill_rect` avec la préparation de ses 5 registres | 28 | 5 `mov`, le `call`, la routine |
| `_print_string` de 5 caractères | 54 | environ 10 par caractère |
| `_print_int` de 5 chiffres | 90 | découpage, push, pop, dessin |
| effacer 100 mots avec une boucle de 4 instructions | 403 | 3 + 100 x 4 |
| la même chose avec `sets` | 103 | 3 de préparation + **un cycle par mot** |

(Les deux dernières lignes sont la raison de connaître `movs` et `sets` : les copies et remplissages de
blocs coûtent un cycle par mot au lieu des quatre d'une boucle. Le
[chapitre 16](16-advanced-features.fr.md#performances) y revient.) Vous pouvez lire les mêmes nombres en RAM :
`v32sim ... --dump=8@0x20 bin/measure.v32` affiche `0 3 14 28 54 90 403 103`, un par ligne.

La même idée s'étend à un jeu entier. `dodge.asm` range le compteur juste avant son `wait` et affiche à
l'écran la valeur de la trame précédente quand vous appuyez sur **Y** ; v32sim mesure la même chose de
l'extérieur :

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=1500 --seed=1 \
         --frame-stats=stats.csv --frame-stats-skip=250 \
         --input='Start@10-12,Left@400-440' bin/dodge.v32
[frame-stats] 1250 frames (first 250 skipped), csv stats.csv
[frame-stats] cpu: mean 0.22%  p95 0.23%  max 0.34%  frames at 100%: 0
[frame-stats] gpu: mean 5.89%  p95 5.91%  max 6.02%  frames at 100%: 0
```

(`--frame-stats-skip=250` laisse de côté le logo du BIOS, qui exécute lui aussi des trames.) Le jeu
dépense environ 0,22 % du budget du processeur : à peu près 550 cycles sur 250 000. Le compteur intégré au
jeu dit la même chose (environ 500 à 700 cycles sur une trame chargée). Vous avez de la place pour **des
centaines de fois** plus de logique de jeu ; le budget de pixels (6 %) est le plus gros consommateur, et
l'essentiel en revient au texte et aux appels de `_fill_rect`. N'optimisez pas avant d'avoir mesuré.

> [!TIP]
> N'utilisez pas `v32sim --fixed-cycles` pendant une mesure : il fait toujours lire 0 à
> `TIM_CycleCounter`, pour que les programmes qui s'en servent comme graine se répètent. Utilisez plutôt
> `--seed=N` pour la reproductibilité.

### Ce que fait un débordement

`overrun.asm` boucle 150 000 fois sur un corps de 2 instructions ; un tour fait donc 300 000 cycles, puis
il fait `wait`. Le CSV par trame, dans les colonnes `frame,cycles,cpu_pct,end` :

```text
251,250000,100.00,b
252,50067,20.03,w
253,250000,100.00,b
254,50003,20.00,w
255,250000,100.00,b
256,50003,20.00,w
```

`b` est une trame terminée par l'épuisement du budget, `w` une trame terminée par `wait`. Le tour commence
dans une trame, est **coupé à 250 000 cycles**, et reprend dans la trame suivante là où il s'était arrêté,
termine ses 50 000 cycles restants et atteint le `wait`. Chaque tour prend donc deux trames : le jeu tourne
à 30 images par seconde, exactement comme décrit plus haut, et le résumé indique `frames at 100%: 75` sur
150. Un jeu dont la mise à jour déborde de temps en temps montre la même chose sous forme d'une brève
saccade.

## Nombres aléatoires

Le générateur est un générateur congruentiel linéaire ; `in R0, RNG_CurrentValue` lit la valeur
**courante** et le fait avancer, et `out RNG_CurrentValue, R0` l'initialise
([RNG dans la référence](../asmref.fr.md#rng)). Lancez `examples/ch07-loop/rng.asm` et il affiche ce que dit
la référence :

![les premières valeurs après une réinitialisation, et après une initialisation](images/ch07-rng.png)

* **Il est déterministe depuis la réinitialisation.** Les premières valeurs sont 1, 48271, 182605794,
  1291394886... ; un jeu qui n'initialise jamais le générateur se joue à l'identique à chaque démarrage.
  C'est parfait pour un replay ou un test, et mauvais pour un jeu.
* **Initialisez-le avec quelque chose qui varie** : dans un jeu, `TIM_FrameCounter` au moment où le joueur
  appuie sur Start (cela dépend du temps qu'il a passé à regarder l'écran titre ; `_start_game` de
  `dodge.asm` fait `in R0, TIM_FrameCounter` / `out RNG_CurrentValue, R0`), ou l'horloge
  `TIM_CurrentTime`.
* **Une graine de 0 est ignorée** (elle bloquerait le générateur) : la ligne « after seed 0 » de `rng.asm`
  montre la suite qui continue simplement. Une graine de 12345 donne pour lectures suivantes 12345,
  595905495, 1558181227.
* **Les valeurs sont toujours positives** (de 1 à 2 147 483 646) ; `imod` donne donc un reste propre et
  non négatif.
* **Réduisez avec `imod`, jamais avec `and`.** Les bits de poids faible de ce type de générateur sont
  faibles. Un dé : `in R2, RNG_CurrentValue` / `imod R2, 6` / `iadd R2, 1`. Un intervalle `lo..hi`, c'est
  `imod` par `hi - lo + 1`, puis `iadd lo` ; `_spawn_block` utilise `imod R0, 32` / `iadd R0, 16` pour une
  largeur de 16 à 47.
* **Une graine fixe donne un niveau reproductible**, si vous consommez les valeurs dans le même ordre.
  Gardez les appels aléatoires hors du code qui s'exécute un nombre variable de fois (comme le dessin).
* **Chaque `in` consomme une valeur.** Le lire deux fois donne deux nombres différents. Ne le lisez pas
  « pour regarder ».

Pour une exécution de v32sim qui démarre toujours de la même façon, `--seed=N` initialise le générateur
au démarrage.

## Assembler le tout

[`examples/ch07-loop/dodge.asm`](examples/ch07-loop/dodge.asm) est un jeu complet sans ressources (il utilise
la police du BIOS et `_fill_rect`) : esquivez les blocs qui tombent avec **Left** et **Right** ; **Start** lance la partie, met en pause
et revient au titre ; **Y** affiche le compteur de cycles. C'est la version en assembleur du
[`dodge.lua` en Lua](../v32lua/06-game-loop-and-timing.fr.md#assembler-le-tout).

```sh
$ cd examples/ch07-loop
$ v32as --build-scripts -o obj/dodge.vbin dodge.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=1500 --seed=1 \
         --screenshot-at=500 --screenshot-file=shot-%d.png \
         --input='Start@10-12,Left@400-440,Y@450-452' bin/dodge.v32
```

![fin de partie après qu'un bloc a touché le joueur, avec le compteur de cycles](images/ch07-dodge.png)

Ce qu'il illustre :

* Une **boucle de trame** avec mise à jour, dessin et un seul `wait` ; la mise à jour et le dessin sont appelés via deux
  tables de sauts indexées par le numéro d'état.
* Une machine **TITLE / PLAY / OVER / PAUSE** où `_start_game` réinitialise tout à l'entrée et initialise le générateur
  aléatoire à partir de `TIM_FrameCounter`.
* **Une réserve** : douze enregistrements de blocs en RAM (`BLOCKS`, `NBLOCKS`, `BLOCK_SIZE`, et les décalages `B_X`,
  `B_Y` ...) ; rien n'est donc créé ni détruit pendant le jeu. Un enregistrement est adressé via un registre pointeur,
  `[R1 + B_Y]`, et la boucle avance le pointeur de `BLOCK_SIZE` : l'idiome de l'assembleur pour « un tableau de
  structures ».
* Un mouvement **à pas fixe** en pixels par trame et des **minuteries par modulo** : l'intervalle d'apparition et la
  vitesse augmentent avec `FRAME`.
* La **collision AABB** : quatre comparaisons, chacune avec un `jt` de sortie quand les boîtes ne peuvent pas se
  chevaucher.
* Le compteur de cycles et le coût en pixels, tous deux mesurés plus haut.

Lancé avec l'entrée ci-dessus : Start à la trame 10 commence une partie, les premiers blocs apparaissent après 40 trames et
tombent à 2 à 4 pixels par trame, un bloc touche le joueur après environ deux secondes (« SURVIVED 2 »), et le compteur
affiche 671 cycles sur cette trame. La compilation optimisée (`bin/dodgeOpt.v32`, produite par `Make.sh`) joue le même jeu.

Quelques idées à essayer :

* Montez `NBLOCKS` à 100 ainsi que le rythme d'apparition, et observez le compteur et
  `--frame-stats`. À partir de quand est-ce le budget de pixels, et non le processeur, qui devient la limite ?
* Ajoutez un cinquième état `STATE_LEVELUP` avec une bannière d'une seconde (un compteur en RAM) ; seules les deux tables
  et un `%define` changent.
* Remplacez les chaînes de comparaisons du test de collision par une macro `AABB` qui prend les quatre bords de la boîte.

---

← [6. Le préprocesseur et les macros](06-preprocessor-and-macros.fr.md) · [Index](README.fr.md) · [8. Graphismes](08-graphics.fr.md) →
