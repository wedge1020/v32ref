[English](09-input.md) | [Español](09-input.es.md) | **Français**

# 9. Entrées

Une console Vircon32 a quatre ports de manette et rien d'autre à lire : ni clavier, ni souris. Chaque manette
rapporte ses onze commandes via des ports d'E/S, et ce rapport est plus riche que « enfoncé ou relâché » :
chaque port contient un **nombre signé de trames**, si bien que *pressé à cette trame*, *maintenu depuis n
trames* et *relâché à cette trame* tiennent tous en une instruction `in` et une comparaison, sans aucun état
conservé dans votre programme. Ce chapitre explique ce que renvoient les ports, comment sélectionner une
manette, les idiomes bâtis sur ce compte (dont la répétition automatique et la charge), et comment tester les
entrées sans manette en main, avec `--input` et `--input2` de v32sim.

La version Lua est le [chapitre 8 de v32lua](../v32lua/08-input.fr.md) ; il couvre aussi le clavier et la souris
de cet environnement, qu'une cartouche Vircon32 n'a pas. Les ports sont listés dans la
[référence de l'assembleur](../asmref.fr.md#input). Les programmes sont dans
[`examples/ch09-input/`](examples/ch09-input/) : `log.asm` (enregistre les valeurs brutes des ports),
`monitor.asm` (un moniteur en direct de quatre manettes) et `patterns.asm` (les idiomes de ce chapitre).

## Sommaire

- [Ce que renvoie une lecture](#ce-que-renvoie-une-lecture)
- [Sélectionner une manette](#sélectionner-une-manette)
- [Maintenu, pressé et relâché](#maintenu-pressé-et-relâché)
- [Répétition automatique et charge](#répétition-automatique-et-charge)
- [Deux joueurs](#deux-joueurs)
- [Tester les entrées sans manette](#tester-les-entrées-sans-manette)
- [Assembler le tout](#assembler-le-tout)

## Ce que renvoie une lecture

Il y a onze ports de commandes : `INP_GamepadLeft`, `Right`, `Up`, `Down` (la croix directionnelle) et
`INP_GamepadButtonA`, `B`, `X`, `Y`, `L`, `R`, `Start`. Chacun renvoie un **entier**, de la même façon :

| Valeur | Signification |
|---|---|
| `n > 0` | maintenu, et c'est la n-ième trame d'affilée (1 = la première trame où il est enfoncé) |
| `-n < 0` | non maintenu, et c'est la n-ième trame d'affilée où il est relâché (-1 = la première trame où il est de nouveau relâché) |
| `3600` / `-3600` | les comptes s'arrêtent à 3600 trames, une minute |
| `-3600` | c'est aussi ce que lit un bouton **jamais touché**, et ce que lit **chaque commande d'une manette déconnectée** |

La valeur est **verrouillée au début de la trame** : lire un port deux fois dans une trame donne le même nombre,
et un appui qui a lieu pendant votre mise à jour est vu à la trame suivante.

`log.asm` enregistre en RAM les ports Right et Left de la manette 1 et le port Right de la manette 2 pour chacune
de ses 24 premières trames, puis v32sim affiche la RAM (`--dump=100` affiche les 100 premiers mots après
l'exécution). Le script maintient Right des trames 3 à 7 et Left des trames 12 à 14 sur la manette 1, et Right
des trames 6 à 8 sur la manette 2 (la trame 0 est la première de la cartouche, pas celle du BIOS) :

```sh
$ v32as --build-scripts -o obj/log.vbin log.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=330 \
         --input='Right@3-7,Left@12-14' --input2='Right@6-8' --dump=100 bin/log.v32
```

Lues comme trois lignes de 24 mots (les 24 premières lignes de la sortie forment la première ligne, et ainsi de
suite), les valeurs sont :

| Trame | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 | 16 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| manette 1 Right | -3600 | -3600 | -3600 | **1** | 2 | 3 | 4 | 5 | **-1** | -2 | -3 | -4 | -5 | -6 | -7 | -8 | -9 |
| manette 2 Right | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | **1** | 2 | 3 | **-1** | -2 | -3 | -4 | -5 | -6 | -7 | -8 |
| manette 1 Left | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | **1** | 2 | 3 | **-1** | -2 |

Tout ce que construit ce chapitre se trouve dans ce tableau :

* Avant le premier contact, une commande lit **-3600**, ni -1 ni 0. « Relâché à cette trame », c'est exactement
  -1 ; un bouton jamais pressé n'est donc *pas* signalé comme venant d'être relâché.
* La trame où il s'enfonce vaut **1** ; la trame où il remonte vaut **-1**.
* Le compte continue dans un sens ou dans l'autre tant que l'état ne change pas.
* Chaque manette est indépendante : la colonne de la manette 2 suit son propre script.

La même exécution montre `CONNECTED[0..3]` : `1 1 0 0`. `INP_GamepadConnected` lit 1 pour une manette qui existe
et 0 pour une manette absente (cette exécution avait un script pour la manette 2, donc v32sim l'a connectée ; la
même exécution sans `--input2` donne `1 0 0 0`).

> [!NOTE]
> Les directions opposées ne sont pas indépendantes. Dans un test où Left était maintenu (trames 8 à 10) alors
> que Right l'était encore (trames 3 à 9), v32sim a lu Right comme 1, 1, -1 et Left comme -1, -1, 1 aux trames 8,
> 9 et 10 : la manette ne peut pas signaler les deux à la fois. Ne scriptez pas des directions opposées ensemble,
> sauf si c'est ce que vous voulez tester, et ne comptez pas sur ce qu'un jeu voit dans ce cas.

## Sélectionner une manette

Il y a un seul jeu de ports de commandes et quatre manettes : **`INP_SelectedGamepad`** (0 à 3) indique laquelle
les ports de commandes décrivent. Écrivez le numéro, puis lisez. Un numéro hors limites est ignoré (la sélection
précédente reste), et la sélection persiste d'une trame à l'autre et à travers votre propre code ; le BIOS peut
donc avoir laissé n'importe quelle manette sélectionnée au démarrage de votre cartouche : **sélectionnez la
manette voulue avant de la lire**, et resélectionnez-la après toute routine qui en sélectionne une autre.

```asm
    mov   R0, 0
    out   INP_SelectedGamepad, R0       ; la manette 1 porte le numéro 0
    in    R1, INP_GamepadRight
```

`INP_GamepadConnected` suit lui aussi la sélection. Une boucle sur les quatre manettes tient donc en quelques
lignes (c'est le début de `log.asm`) :

```asm
    mov   R1, 0                         ; R1 = numéro de manette
    mov   R2, CONNECTED                 ; adresse en RAM des résultats
_conn:
    out   INP_SelectedGamepad, R1
    in    R0, INP_GamepadConnected
    mov   [R2], R0
    iadd  R2, 1
    iadd  R1, 1
    mov   R0, R1
    ilt   R0, 4
    jt    R0, _conn
```

Les manettes présentes dépendent de ce qui est branché (dans v32sim, la manette 1 est connectée et les autres
seulement quand un script les pilote). Un jeu qui gère deux joueurs doit donc *vérifier* `INP_GamepadConnected`
avant de traiter la manette 2 comme un joueur (voir [Deux joueurs](#deux-joueurs)).

`monitor.asm` montre tout cela en direct : une colonne par manette, l'indicateur de connexion, et la valeur brute
de chaque commande (en vert quand elle est maintenue, en gris sinon) :

```sh
$ v32as --build-scripts -o obj/monitor.vbin monitor.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=700 --screenshot-at=40 --screenshot-file=shot-%d.png \
         --input='A@5-60,Right@10-30,Start@20-22' --input2='B@15-45,Up@12-100' bin/monitor.v32
```

![le moniteur à quatre manettes : manettes 1 et 2 connectées avec leurs valeurs en direct, manettes 3 et 4 non](images/ch09-monitor.png)

(Les manettes 3 et 4 affichent NOT CONNECTED et -3600 sur chaque port ; Right et Start de la manette 1 affichent
-10 et -18, relâchés depuis autant de trames.) Le programme tient en une macro, `ROW "NAME", port`, qui affiche un
nom et la valeur du port, appelée onze fois par colonne ; servez-vous-en comme outil de diagnostic dans votre
propre jeu.

## Maintenu, pressé et relâché

Les trois états sont trois comparaisons d'un même `in` :

| Question | Test | Dans `hw.inc` |
|---|---|---|
| maintenu (enfoncé maintenant) | port `> 0` | `HELD reg, port` |
| pressé (enfoncé à cette trame) | port `== 1` | `PRESSED reg, port` |
| relâché (remonté à cette trame) | port `== -1` | `in` et `ieq reg, -1` (pas de macro) |
| maintenu depuis au moins n trames | port `>= n` | `in` et `ige` |

```asm
    PRESSED R0, INP_GamepadButtonA      ; R0 = 1 à la première trame où A est enfoncé, sinon 0
    jf      R0, _no_a
    ...                                 ; tirer, sauter, basculer : une fois par appui
_no_a:
```

`jf` et `jt` testent un registre ; ces macros laissent donc un 0/1 sur lequel vous pouvez brancher. Utilisez
**maintenu** pour ce qui dure (marcher, un bouton de tir maintenu), **pressé** pour ce qui arrive une fois par
appui (sauter, ouvrir un menu, basculer un réglage, tirer un coup) et **relâché** pour ce qui arrive quand on
lâche (un tir chargé, un bouton qui doit aussi être « lâché » pour compter). Comme le port compte, vous gardez
rarement une variable « était enfoncé à la trame précédente » : `patterns.asm` n'en a aucune pour A ni pour X.

Quelques détails qui piègent :

* **Testez l'appui avec `== 1`, pas `> 0`** : `> 0` signifie « maintenu » et se déclenche à chaque trame.
* **Un appui qui commence pendant une trame de pause ou de chargement est perdu pour « pressé »** si votre code n'a
  pas lu le port à cette trame : la valeur passe à 2. Lisez à chaque trame, même dans un état qui ignore le bouton,
  si vous devez capter chaque appui (ou testez 1 ou 2, dans les états où l'on peut entrer bouton enfoncé).
* **Diagonales :** la croix directionnelle est faite de quatre ports indépendants ; une diagonale, c'est donc deux
  « maintenu », pas un angle. Normalisez si la vitesse en diagonale compte.

## Répétition automatique et charge

Comme le port compte les trames, **il est son propre minuteur**. Deux motifs de `patterns.asm` :

**Répétition automatique** : agir à la première trame, puis après un délai agir toutes les quelques trames, comme
la touche de curseur d'un éditeur de texte. Le compte moins le délai, modulo la cadence :

```asm
%define REPEAT_DELAY  20                ; trames de maintien avant que la répétition commence
%define REPEAT_RATE   6                 ; puis une répétition toutes les REPEAT_RATE trames

; REPEAT reg, tmp, port    reg = 1 à la trame où le bouton s'enfonce, puis de nouveau toutes les
;   REPEAT_RATE trames une fois qu'il est maintenu depuis REPEAT_DELAY ; sinon 0.
%macro REPEAT 3
    in    %1, %3
    mov   %2, %1
    ieq   %2, 1
    jt    %2, %%yes                     ; la première trame
    mov   %2, %1
    igt   %2, REPEAT_DELAY
    jf    %2, %%no                      ; pas maintenu assez longtemps
    isub  %1, REPEAT_DELAY
    imod  %1, REPEAT_RATE
    ieq   %1, 0                         ; toutes les REPEAT_RATE trames après le délai
    jmp   %%done
%%yes:
    mov   %1, 1
    jmp   %%done
%%no:
    mov   %1, 0
%%done:
%endmacro
```

(Les étiquettes `%%` appartiennent à chaque expansion ; la macro peut donc être utilisée deux fois, pour Up et pour
Down ; voir le [chapitre 6](06-preprocessor-and-macros.fr.md#étiquettes-locales).) Utilisez `REPEAT R0, R1, INP_GamepadDown`
et testez `R0` : le menu de cinq éléments avance d'un cran à l'appui, attend 20 trames, puis avance toutes les 6
trames. `imod` est le reste signé, et le compte est positif ici.

**Charge** : le port *est* la charge tant que le bouton est maintenu ; aucun compteur n'est donc conservé.
Bornez-le, affichez-le, et tirez au relâchement avec la valeur de la trame précédente :

```asm
    in    R0, INP_GamepadButtonB
    ieq   R0, -1                        ; relâché à cette trame ?
    jf    R0, _no_fire
    mov   R0, [LAST_CHARGE]             ; la charge de la dernière trame où il était maintenu
    mov   [LAST_SHOT], R0
_no_fire:
    in    R0, INP_GamepadButtonB
    CLAMP R0, 0, MAX_CHARGE             ; <= 0 signifie non maintenu : la charge vaut 0
    mov   [LAST_CHARGE], R0
```

Un second motif du même programme est une **vitesse** pilotée par la croix directionnelle : les directions
maintenues ajoutent `ACCEL` à chaque trame, le frottement retire `FRICTION` vers 0 quand aucune ne l'est, la vitesse
est bornée et la position (en 1/16 de pixel) l'intègre. C'est la macro `ACCELERATE vel, minus_port, plus_port`, une
fois par axe ; c'est le point de départ de tout jeu avec de l'inertie. Lancez-le :

```sh
$ v32as --build-scripts -o obj/patterns.vbin patterns.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=700 --screenshot-at=100 --screenshot-file=shot-%d.png \
         --input='Down@5-30,A@40-42,X@45-47,B@50-110,Right@60-90,Down@70-85' bin/patterns.v32
```

![le menu avec son curseur, les compteurs, la barre de charge, et la balle dans l'arène](images/ch09-patterns.png)

## Deux joueurs

Deux joueurs, c'est le même code avec une autre manette sélectionnée. Écrivez la mise à jour sous forme d'une
**routine qui prend le numéro de manette** (ou bouclez sur une liste de joueurs) et gardez l'état de chaque joueur
dans un tableau indexé par ce numéro, plutôt que de copier le code :

```asm
; _update_player : R0 = numéro du joueur (0..3) ; le x du joueur est PLAYER_X[R0]
_update_player:
    out   INP_SelectedGamepad, R0       ; chaque `in` ci-dessous lit cette manette
    in    R1, INP_GamepadLeft
    ...
    ret

    mov   R0, 0
    call  _update_player
    mov   R0, 1
    call  _update_player
```

(`patterns.asm` est à un seul joueur ; `monitor.asm` montre la boucle sur les quatre manettes avec une adresse de
base par colonne.) Ce qui est propre au jeu à deux :

* **Vérifiez `INP_GamepadConnected`** pour la seconde manette une fois au démarrage (ou à chaque trame, si le joueur
  peut se brancher plus tard : un jeu peut laisser le joueur 2 *rejoindre* la partie quand la manette 2 signale
  Start pour la première fois). Une manette déconnectée lit -3600 sur chaque port, ce qui signifie « non maintenu »
  et jamais « pressé » ; un jeu qui ne s'en soucie pas traite donc simplement le joueur absent comme inactif.
* **Une seule manette sélectionnée à la fois** : la boucle doit sélectionner avant de lire. Une routine qui laisse
  l'autre manette sélectionnée est le bogue classique du jeu à deux : le joueur 1 se dirige avec les boutons du
  joueur 2.
* **L'état de chaque joueur en mémoire** : avec 4 manettes et des enregistrements de taille fixe, `[PLAYER_X + R0]`
  n'est pas permis (une adresse est de la forme `[register + integer]`) ; calculez donc l'adresse dans un registre :
  `mov R2, R0` / `iadd R2, PLAYER_X` / `mov R3, [R2]`.
* Dans v32sim, `--input` pilote la manette 1 et `--input2` la manette 2 (`--input-port=N` déplace le premier script
  vers une autre manette) ; c'est ce qu'a utilisé l'enregistrement ci-dessus.

## Tester les entrées sans manette

Chaque programme de ce chapitre a été exécuté dans v32sim avec une entrée scriptée : sans clavier, sans manette. La
syntaxe est `BUTTON[+BUTTON]@FIRST-LAST,...`, où les trames sont comptées à partir de la première de la cartouche
(le logo du BIOS n'est pas compté) et où les noms sont `Left`, `Right`, `Up`, `Down`, `A`, `B`, `X`, `Y`, `L`, `R`,
`Start`. Avec `--screenshot-at=FRAMES`, vous obtenez une image à n'importe quelle trame, et avec `--dump` la RAM à la
fin : à eux deux, ils couvrent presque tous les tests d'entrées. Pour un script plus long, `--input=@FILE` le lit
depuis un fichier. L'idiome d'un test de non-régression est celui que montre `log.asm` : **enregistrer en RAM ce que
renvoient les ports, exécuter avec un script, et comparer le vidage avec ce que le tableau ci-dessus dit qu'il doit
être**.

## Assembler le tout

Compilez les trois programmes depuis `examples/ch09-input` comme indiqué plus haut. Idées à essayer :

* Dans `patterns.asm`, faites boucler le menu **seulement sur un appui**, jamais sur une répétition, pour que
  maintenir Down s'arrête au dernier élément.
* Ajoutez un **double appui** : mémorisez la trame du dernier appui (utilisez `TIM_FrameCounter`) et comparez.
* Faites enregistrer par `log.asm` le port **Start** de la manette 1 pendant une pause, et voyez ce que lit un bouton
  maintenu pendant un changement d'état.
* Écrivez `_update_player` pour deux vaisseaux qui se dirigent avec la croix directionnelle et tirent avec A, et
  testez-le avec `--input` et `--input2`.

---

← [8. Graphismes](08-graphics.fr.md) · [Index](README.fr.md) · [10. Son](10-sound.fr.md) →
