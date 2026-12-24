[English](10-sound.md) | [Español](10-sound.es.md) | **Français**

# 10. Son

Le son de Vircon32 est aussi simple que ses graphismes et suit le même schéma : un **son** est une ressource de la
cartouche (de simples échantillons, comme une texture n'est que des pixels), et un **canal** est un lecteur que vous
pointez sur un son puis que vous démarrez, avec un volume, une vitesse et une boucle facultative. Il y a 16 canaux ; jusqu'à
16 sons peuvent donc se superposer, et toute la programmation audio se résume à une poignée d'écritures de ports. Ce
chapitre couvre le modèle, la préparation des sons, la lecture d'un effet, la mise en boucle d'une musique avec une
introduction, le partage des 16 canaux entre musique et effets, et la façon dont V32SYNTH joue une musique écrite sous
forme de notes pour une petite partie de l'espace de la cartouche.

La version Lua est le [chapitre 9 de v32lua](../v32lua/09-sound.fr.md) ; les ports sont dans la
[référence de l'assembleur](../asmref.fr.md#spu). Les programmes sont dans
[`examples/ch10-sound/`](examples/ch10-sound/) : `sound.asm` (un juke-box : la musique sur un canal, les effets sur les
autres), `probe.asm` (enregistre ce que rapportent les ports du SPU pendant que des sons jouent), `make_assets.py` (écrit
les trois fichiers WAV) et `synth/` (un même air joué en notes V32SYNTH et sous forme d'enregistrement).

> [!NOTE]
> **Comment les affirmations ont été vérifiées.** Chaque affirmation de ce chapitre a été vérifiée dans v32sim en lisant
> l'**état** (`SPU_ChannelState`, `SPU_ChannelPosition`) trame par trame, et par des captures d'écran de l'affichage des
> canaux du juke-box. Ce qu'un son donne à l'oreille (un volume confortable, une hauteur agréable), c'est à vous d'en juger
> dans votre propre jeu.

## Sommaire

- [Le modèle du SPU](#le-modèle-du-spu)
- [Préparer les sons](#préparer-les-sons)
- [Jouer un effet sonore](#jouer-un-effet-sonore)
- [Musique et boucles](#musique-et-boucles)
- [Canaux](#canaux)
- [La musique en notes : V32SYNTH](#la-musique-en-notes--v32synth)
- [Assembler le tout](#assembler-le-tout)

## Le modèle du SPU

La puce sonore (SPU) a deux sortes d'objets, chacune avec ses propres ports et son propre objet *sélectionné*, comme le
GPU a une texture et une région sélectionnées :

| | Sons | Canaux |
|---|---|---|
| Combien | jusqu'à **1024** dans la cartouche (plus celui du BIOS, numéro -1) | **16**, numérotés de 0 à 15 |
| Ce qu'ils sont | les données audio et leurs réglages de boucle | un lecteur : il joue un son à la fois |
| Sélectionnés par | `SPU_SelectedSound` | `SPU_SelectedChannel` |
| Ports | `SPU_SoundLength` (lecture seule), `SPU_SoundPlayWithLoop`, `SPU_SoundLoopStart`, `SPU_SoundLoopEnd` | `SPU_ChannelState` (lecture seule), `SPU_ChannelAssignedSound`, `SPU_ChannelVolume`, `SPU_ChannelSpeed`, `SPU_ChannelLoopEnabled`, `SPU_ChannelPosition` |

S'y ajoutent `SPU_GlobalVolume` (de 0 à 2, 1 par défaut) et `SPU_Command`. Les échantillons sont en 16 bits **stéréo**
à 44 100 Hz ; une trame à 60 images par seconde fait donc 735 échantillons, et une seconde de son occupe 176 400 octets
dans la cartouche. Toutes les longueurs et positions sont comptées en **échantillons**, sous forme d'entiers.

Un **canal** est toujours dans l'un de trois états, lu sur `SPU_ChannelState` : **arrêté** (`SPUChannelState_Stopped`,
0x40), **en pause** (0x41, il garde sa position) ou **en lecture** (0x42). Les commandes sont
`SPUCommand_PlaySelectedChannel`, `PauseSelectedChannel`, `StopSelectedChannel`, et pour tous les canaux à la fois
`PauseAllChannels`, `ResumeAllChannels` et `StopAllChannels` ([SPU commands](../asmref.fr.md#commandes-du-spu)). Play sur un
canal *en pause* le fait reprendre ; Play sur un canal arrêté ou en lecture le fait partir du début. Un canal sans boucle
s'arrête de lui-même à la fin de son son.

Les règles des ports à connaître (toutes vérifiées sur la logique officielle) :

* **Les valeurs hors limites n'échouent jamais.** Un volume au-dessus de 8 est borné à 8 (en dessous de 0, à 0), une
  vitesse au-dessus de 128 à 128, les positions à la longueur du son ; un numéro hors de la plage valide pour
  `SPU_SelectedSound`, `SPU_SelectedChannel` ou `SPU_ChannelAssignedSound` est ignoré (l'ancienne valeur reste).
* **Le volume final vaut `SPU_GlobalVolume * SPU_ChannelVolume`.** Le **volume par défaut d'un canal est 0.5**, pas
  1.0 : un programme qui ne le règle jamais joue à mi-amplitude.
* **Le volume et la vitesse sont des flottants** : `out SPU_ChannelVolume, 0.8`. Une vitesse de 1.0 donne la hauteur et
  le tempo d'origine, 2.0 une octave plus haut et deux fois plus vite, 0.5 une octave plus bas et deux fois plus
  lentement : le son est rééchantillonné, il n'y a pas de « hauteur » séparée.
* **`SPU_ChannelAssignedSound` ne change que lorsque le canal est arrêté.** L'écrire sur un canal en lecture ou en pause
  ne fait rien.
* **La boucle est une propriété du *son*, copiée dans le canal par Play** (voir [Musique et boucles](#musique-et-boucles)),
  ce qui cache un piège classique.

## Préparer les sons

Un son de cartouche est un fichier `.vsnd` produit par l'outil officiel **wav2vircon** à partir d'un fichier WAV. Vous ne
le lancez jamais à la main ([chapitre 5](05-build-pipeline.fr.md#scripts-de-compilation-générés)) ; vous nommez le WAV dans le
source, comme pour les textures :

```asm
%sound   SND_BLIP  "assets/blip.wav"
%sound   SND_COIN  "assets/coin.wav"
%sound   SND_THEME "assets/theme.wav"
```

`SND_BLIP` et les autres sont des constantes qui contiennent les numéros de son (0, 1, 2 dans l'ordre des directives). Le
script de compilation généré lance `wav2vircon assets/blip.wav -o obj/blip.vsnd` pour chacun. (Un son dans un autre
format, comme MP3 ou Ogg, est converti par le convertisseur communautaire
[MEDIAtoVIRCON](05-build-pipeline.fr.md#autres-formats-de-médias--mediatovircon) ; ce qui suit concerne le WAV et l'outil de
base.)

Ce que fait le wav2vircon officiel (Dev Tools v26.11.05, de Javier Carracedo) : il charge le WAV avec SDL et **le
convertit en stéréo 16 bits signée à 44 100 Hz**, quel que soit l'original (le mono est dupliqué sur les deux canaux ; les
autres fréquences sont rééchantillonnées), puis écrit les échantillons avec un petit en-tête. Ses options sont `-o file` et
`-r rate` (la fréquence d'échantillonnage de sortie ; par défaut les 44 100 natifs de la console ; `-r 0` garde celle de
l'entrée). N'importe quel WAV que SDL comprend fera donc l'affaire, mais pour le meilleur résultat, fournissez ce
qu'utilise la console : 44,1 kHz, 16 bits.

Trois bonnes pratiques pour les ressources :

* **La taille.** Quatre octets par échantillon : le thème de 3 secondes de ce chapitre (132 300 échantillons) fait
  529 244 octets, le blip de 0,1 seconde 17 684. Une cartouche peut contenir jusqu'à 256 Mio d'échantillons, mais un
  téléchargement reste un téléchargement : gardez la musique courte et **utilisez les boucles** pour la durée.
* **Les clics.** Un son qui commence ou finit sur un échantillon non nul fait un clic. Le générateur `make_assets.py`
  applique un fondu d'entrée et de sortie à chaque note, pour que chaque fichier commence et finisse sur du silence, et la
  jonction de la boucle ci-dessous est silencieuse elle aussi. Éditez les sons dans un éditeur audio avec un fondu au
  passage par zéro, pas avec une coupure franche.
* **Le mono est du gaspillage.** Le format est stéréo ; une source mono est stockée deux fois.

`make_assets.py` (bibliothèque standard seulement : `wave`, `struct`, `math`) écrit `assets/blip.wav` (0,1 s d'onde
carrée, 4 410 échantillons), `assets/coin.wav` (0,25 s, deux tons montants, 11 025 échantillons) et `assets/theme.wav`
(3 s : une introduction de 0,5 s et un corps de 2,5 s destiné à se répéter, 132 300 échantillons). Les trois sont
versionnés ; vous n'avez donc pas besoin de le lancer.

## Jouer un effet sonore

Jouer un son, c'est : sélectionner un canal, lui assigner le son, régler le volume et la vitesse si les valeurs par
défaut ne vous conviennent pas, et envoyer Play.

```asm
    out   SPU_SelectedChannel,      1               ; choisir le canal 1
    out   SPU_ChannelAssignedSound, SND_COIN        ; il jouera ce son (le canal doit être arrêté)
    out   SPU_ChannelVolume,        1.0
    out   SPU_ChannelSpeed,         1.0
    out   SPU_Command, SPUCommand_PlaySelectedChannel
```

Le canal garde ses réglages ; un effet qui joue toujours sur le même canal n'a donc besoin de l'assignation qu'une fois.
Le son joue **en arrière-plan** : l'appel revient immédiatement et l'audio est mixé pendant que votre jeu continue, 735
échantillons par trame. Rien dans le code ne l'attend.

`SPU_ChannelPosition` en est la lecture. **`probe.asm`** démarre quatre canaux à la trame 0 et enregistre l'état et la
position des premiers canaux à chaque trame. Le canal 0 joue une fois le blip de 4 410 échantillons :

```sh
$ v32as --build-scripts -o obj/probe.vbin probe.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=330 --dump=200 bin/probe.v32
```

(`--dump=200` affiche 200 mots de RAM, un par ligne ; le programme écrit les états à 0x00 + 0x20 par canal + trame, et les
positions à 0x80 et 0xA0.) En les relisant, pour le canal 0 :

| Trame | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|---|
| état | 0x40 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x40 | 0x40 |
| position | 0 | 735 | 1470 | 2205 | 2940 | 3675 | 0 | 0 |

L'état est *arrêté* à la trame 0 (l'enregistrement est fait avant le Play), puis *en lecture* pendant cinq trames, en
avançant d'exactement **735 échantillons par trame**, et quand les 4 410 échantillons du son sont épuisés à la trame 6, le
canal **s'arrête de lui-même** et la position revient à 0. La logique officielle de la console (`v32orun`) a donné les
mêmes nombres. Un effet ne demande aucun nettoyage.

Comme c'est une machine à états à cadence fixe, vous pouvez aussi **demander si un effet joue encore**
(`in R0, SPU_ChannelState`, à comparer avec `SPUChannelState_Playing`), par exemple pour attendre la fin d'un jingle avant
de passer à l'écran suivant.

> [!NOTE]
> `hw.inc` n'a pas de macros pour le SPU (une suggestion pour la bibliothèque, puisque tout programme qui fait du son les
> écrit). `sound.asm` en définit trois petites, locales : `SELECT_CHANNEL n`, `SPU_DO command` et `CHANNEL_STATE reg` ; le
> code se lit ainsi `SPU_DO SPUCommand_PlaySelectedChannel` plutôt qu'un `out` nu.

## Musique et boucles

Une musique est un long son qui joue **en boucle**. Une boucle se définit sur le **son**, par trois ports :

```asm
    out   SPU_SelectedSound,     SND_THEME
    out   SPU_SoundLoopStart,    22050          ; échantillon où commence la répétition
    out   SPU_SoundLoopEnd,      132299         ; le dernier échantillon de la boucle (inclus) ; par défaut longueur - 1
    out   SPU_SoundPlayWithLoop, 1              ; chaque Play de ce son boucle
```

Le thème est une introduction de 0,5 seconde (22 050 échantillons) suivie d'un corps de 2,5 secondes. Avec
`LoopStart = 22050`, l'introduction joue **une fois** et, quand la lecture atteint la fin, elle revient à 22 050 et rejoue
le corps, indéfiniment. Avec les valeurs par défaut (début à 0), tout le fichier se répète, introduction comprise. Les
points de boucle ne sont pas remis à zéro quand le son s'arrête ; réglez-les donc une seule fois, au démarrage
(`sound.asm` le fait, dans `_main`).

> [!WARNING]
> **L'indicateur de boucle est copié du son vers le canal par Play.** `SPU_ChannelLoopEnabled` est la *copie* du canal, et
> **chaque Play l'écrase** avec le `SPU_SoundPlayWithLoop` du son. Écrire `SPU_ChannelLoopEnabled` **avant** Play ne sert
> donc à rien (l'indicateur écrit est remplacé), et un son dont l'indicateur vaut 0 ne boucle jamais. Soit vous réglez
> `SPU_SoundPlayWithLoop` sur le son (le mieux pour une musique), soit vous écrivez `SPU_ChannelLoopEnabled` **après** Play,
> sur le canal en lecture.

`probe.asm` teste les trois variantes à la fois avec une boucle de 4 trames (positions 0..2939 du thème : 2 940
échantillons font exactement quatre trames), pour que le retour en arrière soit visible. Le canal 1 a l'indicateur sur le
son ; le canal 2 écrit l'indicateur du canal après Play ; le canal 3 l'écrit **avant** Play :

| Trame | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | ... | 31 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| position du canal 1 (indicateur sur le son) | 0 | 735 | 1470 | 2205 | **1** | 736 | 1471 | 2206 | 2 | 737 | ... | 2212 |
| état du canal 1 | 0x40 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | ... | 0x42 |
| état du canal 2 (indicateur réglé après Play) | 0x40 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | ... | 0x42 |
| état du canal 3 (indicateur réglé avant Play) | 0x40 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | **0x40** | 0x40 | 0x40 | 0x40 | ... | 0x40 |

Les canaux 1 et 2 jouent encore à la trame 31, bien après la fin qu'aurait eue le blip de 4 410 échantillons du canal 2 ;
le canal 3, dont l'indicateur a été écrasé, **s'est arrêté à la trame 6 comme le blip simple**. La position du canal 1
revient en arrière à la trame 4 (après 2 940 échantillons) et lit 1, 2, 3 ... au même point de chaque tour : la position
avance d'un échantillon à chaque retour (la logique officielle donne les mêmes nombres : `1`, `2`, `3`, `4`, `5`, `6`, `7`
aux trames 4, 8, 12, ...) ; la boucle est donc plus longue d'un échantillon que ne le suggèrent ses deux points. C'est
imperceptible à 44,1 kHz, et ne compte que pour un programme qui se synchronise sur la boucle. (C'est un détail matériel
plutôt qu'une fonctionnalité ; ne bâtissez rien dessus.)

`sound.asm` en est l'application : un juke-box avec la musique sur le **canal 0** et la boucle réglée une fois.
Démarrez-la, mettez-la en pause, changez son volume et sa vitesse :

```asm
_start_music:
    out   SPU_ChannelAssignedSound, SND_THEME   ; accepté seulement quand le canal est arrêté
    mov   R0, [MUSIC_VOL]
    out   SPU_ChannelVolume, R0
    mov   R0, [MUSIC_SPEED]
    out   SPU_ChannelSpeed, R0
    SPU_DO SPUCommand_PlaySelectedChannel       ; copie l'indicateur de boucle du son dans le canal
    ret
```

Les commandes, dans la partie mise à jour de la trame : **X** démarre la musique si le canal est arrêté et l'arrête sinon ;
**Y** met en pause un canal en lecture et fait reprendre un canal en pause (Play sur un canal en pause le fait reprendre,
là où il en était) ; **Up/Down** modifient le volume du canal de 0.01 par trame tant qu'ils sont maintenus (borné avec
`fmax`/`fmin` à 0..2) ; **Left/Right** modifient la vitesse (0.25..4 : la musique devient plus lente et plus grave, plus
rapide et plus aiguë). Le volume et la vitesse sont écrits sur le canal à chaque trame, et ils agissent *pendant la
lecture* ; `SPU_GlobalVolume` est le réglage général de tous les canaux à la fois (une option « muet » ou de volume dans un
écran de réglages).

Deux faits utiles : **Pause** garde la position, **Stop** la perd (le Play suivant repart de 0, ou du début de
l'introduction), et **StopAllChannels** est ce que fait un jeu quand il quitte un niveau ou quand on appuie sur Start dans
un écran de pause. Mettre la musique en pause quand le jeu est en pause, c'est `PauseAllChannels` / `ResumeAllChannels`,
mais les effets se mettent alors en pause eux aussi, ce qui est généralement ce que veut une pause.

## Canaux

Seize canaux forment une réserve. Un jeu avec une musique et une douzaine d'effets a besoin d'une politique, et la plus
simple qui fonctionne est :

1. **Réservez des canaux pour les sons longs.** La musique reçoit un canal fixe (ici 0) que les effets ne touchent jamais ;
   une rafale d'explosions ne peut donc pas la couper.
2. **Les effets prennent n'importe quel canal libre** : parcourez les autres à la recherche d'un canal *arrêté* (le SPU
   vous le dit : un effet joué une fois s'arrête de lui-même), et jouez sur le premier trouvé.
3. **Quand tous sont occupés, volez-en un** : choisissez-en un (le plus ancien, le plus discret, ou simplement à tour de
   rôle) et remplacez son son. Un canal volé est d'abord **arrêté**, car son assignation ne change que lorsqu'il est
   arrêté.

C'est `_alloc_channel` et `_play_fx` dans `sound.asm` :

```asm
; _alloc_channel : sortie R0 = un canal arrêté dans 1..15 s'il y en a un ; sinon le suivant à tour de rôle
_alloc_channel:
    mov   R0, FIRST_FX
.scan:
    out   SPU_SelectedChannel, R0
    in    R1, SPU_ChannelState
    ieq   R1, SPUChannelState_Stopped
    jt    R1, .found                    ; un canal libre : il reste aussi sélectionné
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, 16
    jt    R1, .scan
    mov   R0, [NEXT_STEAL]              ; les 15 sont occupés : on vole à tour de rôle
    mov   R1, R0
    iadd  R1, 1
    imod  R1, 15
    mov   [NEXT_STEAL], R1
    iadd  R0, FIRST_FX
    out   SPU_SelectedChannel, R0
.found:
    ret

; _play_fx : R1 = son, R2 = vitesse (flottant).  Le joue une fois sur un canal libre.
_play_fx:
    call  _alloc_channel
    SPU_DO SPUCommand_StopSelectedChannel       ; un canal volé doit s'arrêter avant de prendre un nouveau son
    out   SPU_ChannelAssignedSound, R1
    out   SPU_ChannelVolume, 1.0
    out   SPU_ChannelSpeed, R2
    SPU_DO SPUCommand_PlaySelectedChannel
    ...
```

Les touches d'effets sont **A**, un blip dont la vitesse vient du générateur aléatoire
([chapitre 7](07-game-loop-and-timing.fr.md#nombres-aléatoires)) dans la plage 0.8 à 1.4, pour que les sons répétés ne sonnent
pas tous pareil, et **B**, la pièce. La rangée de seize carrés en bas est l'état en direct des canaux, dessiné par la boucle
qui lit `SPU_ChannelState` pour chacun (gris : arrêté, jaune : en pause, vert : en lecture). Appuyez sur X pour lancer la
musique, puis tapez rapidement sur A : les carrés des blips apparaissent et disparaissent l'un après l'autre, le premier
carré (la musique) reste vert.

![le juke-box : état et position de la musique, volume et vitesse, et les seize carrés des canaux](images/ch10-sound.png)

```sh
$ v32as --build-scripts -o obj/sound.vbin sound.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=700 --screenshot-at=60 --screenshot-file=shot-%d.png \
         --input='X@5-7,A@20-22,A@24-26,B@28-30,Up@35-45' bin/sound.v32
```

Ce qu'il faut retenir du SPU dans un vrai jeu :

* **À chaque trame, le son avance tout seul** ; rien n'a besoin d'être « mis à jour » depuis la boucle principale. Un jeu
  qui cale (une trame très longue) fait quand même jouer à son son les 735 échantillons de la trame.
* **Ne jouez pas un son à chaque trame** : Play sur un canal en lecture le *relance* depuis le début ; un bouton maintenu
  qui joue un bruit de pas à chaque trame sonne donc comme un bourdonnement. Jouez à l'appui, ou quand une minuterie
  ([chapitre 7](07-game-loop-and-timing.fr.md#minuteries-et-compteur-de-trames)) le permet.
* **Beaucoup d'exemplaires d'un même son** demandent beaucoup de canaux, ou une coupure délibérée : l'allocation
  ci-dessus donne un effet qui se superpose au lieu d'un effet qui bégaie.
* **Vérifiez l'état, ne gardez pas d'indicateur « en lecture »** : le canal fait foi (il s'arrête de lui-même), un
  indicateur en RAM devient vite obsolète.
* **Réinitialisez au redémarrage d'une partie** : `StopAllChannels`, ainsi que le volume et la vitesse de chaque canal que
  vous avez modifié (ils persistent comme tous les réglages du SPU).

## La musique en notes : V32SYNTH

Tous les sons vus jusqu'ici sont des échantillons, et les échantillons coûtent 176 400 octets de cartouche par seconde
(stéréo 16 bits à 44,1 kHz, quel qu'ait été le WAV). La plupart des musiques de jeu, ce sont quelques instruments qui
jouent des notes. **V32SYNTH**, un synthétiseur de sons partagé par tous les outils v32, garde les choses ainsi : un
fichier texte `.tone` contient des instruments et des morceaux écrits en MML, `%tone` le transforme en une banque de notes
(2 mots par note) plus un court son en boucle par forme d'onde, et un lecteur d'environ 800 mots, appelé une fois par
trame, démarre ces sons sur les canaux 4 à 15 et écrit à chaque trame leur volume (l'enveloppe) et leur vitesse (la
hauteur, avec vibrato et glissements). Il n'utilise rien d'autre que les ports de ce chapitre : une note, c'est Stop,
assigner l'onde, le volume, la vitesse, Play.

[`examples/ch10-sound/synth/`](examples/ch10-sound/synth/) joue un même air de deux façons, en notes V32SYNTH et sous forme
d'un enregistrement fait à partir du même fichier, et A permet de passer de l'un à l'autre.

### Le fichier .tone

`tune.tone` (abrégé) :

```text
tempo 140

instrument lead  wave=pulse25  vol=0.40 adsr=1,8,0.6,8 vibrato=0.15,6,14
instrument bass  wave=nestri   vol=0.60 adsr=0,4,0.8,3
instrument kick  wave=sine     vol=0.70 adsr=0,10,0,0 slide=-1.6 pitch=c3

song theme loop
1: @lead o5 l8 e g >c4< b g e d | c d e g a4 g e | f a >c4< a f e d | d e f g b4 a g
3: @bass o2 l8 [[c c >c< c]2 [a a >a< a]2 [f f >f< f]2 [g g >g< g]2]2
4: @kick l4 [c r c r]8
end

sfx coin
1: @chime o6 l32 b >e8
end
```

Un instrument, c'est une forme d'onde (`sine`, `triangle`, `nestri`, `saw`, `square`, `pulse25`, `pulse12`, `noise`,
`pnoise`, ou l'une des ondes douces `epiano`, `organ`, `strings`, `reed`, `flute`, `brass`, `marimba` et `choir`, qui demandent v32as `20261219-dev` ou plus récent), un volume et une enveloppe (`adsr=1,8,0.6,8` : montée en 1 trame, descente en 8 jusqu'à 60 %, maintien,
extinction en 8). Une ligne de canal est en MML : `c d e f g a b` les notes, `8` une croche, `>` `<` une octave plus haut
et plus bas, `l8` la durée par défaut, `[ ... ]2` une répétition. Chaque forme d'onde est un son de P + 1 échantillons
bouclé de 0 à P (P = 256 pour les sons tonals) ; la période de la boucle vaut donc exactement P (encore la
[règle de longueur de boucle](#musique-et-boucles)), et la hauteur d'une note n'est rien d'autre que `SPU_ChannelSpeed`.
Le format complet est décrit dans `docs/SYNTH.md` de v32as.

### %tone et les appels

```asm
%sound   SND_TUNE "obj/tune.wav"        ; son 0 : les ondes de %tone sont numérotées après lui

_main:
    mov   R0, _tunes_theme              ; un morceau : une étiquette de la banque
    call  _synth_play
_frame:
    PRESSED R0, INP_GamepadButtonB
    jf    R0, _no_b
    mov   R0, _tunes_coin               ; un effet, par-dessus la musique
    call  _synth_sfx
_no_b:
    call  _synth_update                 ; faire avancer chaque voix d'une trame, avant le wait
    ; ... dessin ...
    wait
    jmp   _frame

%include "../../lib/text.asm"
%tone tunes "tune.tone"                 ; la banque et le lecteur : après le code, comme les bibliothèques
```

`%tone` lit le fichier (une erreur le nomme, avec la ligne), écrit les ondes sous forme de `v32synth_<wave>.wav` à côté et
les ajoute aux sons de la cartouche comme le ferait `%sound`, place le lecteur et la banque à l'endroit de la ligne, et
donne une étiquette à chaque morceau, effet et instrument : `_tunes_theme`, `_tunes_coin`, `_tunes_lead`. Les appels
préservent tous les registres sauf R0 : `_synth_play` et `_synth_sfx` (R0 = un morceau ou un effet), `_synth_stop` (R0 =
une entrée, ou 0 pour la musique), `_synth_playing`, `_synth_volume` (R0 = 0..15) et `_synth_note` (R0 voix, R1
instrument, R2 note MIDI, R3 trames, R4 volume). `_synth_volume_music` et `_synth_volume_sfx` (R0 = 0..15) règlent les deux groupes séparément, et `_synth_volume_voice` (R0 voix 1..12, R1 0..15 ; demande v32as `20261220-dev` ou plus récent) une seule voix. Le lecteur garde 247 mots de RAM à 0x3F0000 (un `%define V32SYNTH_RAM`
avant le `%tone` les déplace), à zéro à la mise sous tension ; il n'y a donc rien à préparer.

Le synthétiseur possède les **canaux 4 à 15**, et il sélectionne des canaux au fil de son travail : après tout appel à
`_synth_*`, resélectionnez votre canal avant de toucher à un port `SPU_Channel*`. Gardez vos propres sons sur les canaux 0
à 3 ; `_alloc_channel` du juke-box, qui distribue les canaux 1 à 15, devrait voir sa plage réduite à 1 à 3 dans un
programme avec un `%tone`.

### Le même air, enregistré

`MEDIAtoVIRCON`, qui convertit les images et les WAV pour la cartouche, joue aussi les fichiers `.tone` ; sa sortie est
exactement ce que produit le lecteur, échantillon pour échantillon :

```sh
$ MEDIAtoVIRCON -o obj/tune.wav tune.tone          # le premier morceau, un passage : 13,72 s
$ MEDIAtoVIRCON -o tune.vsnd tune.tone             # ou directement en VSND
$ MEDIAtoVIRCON --song theme --loops 2 -o long.wav tune.tone
```

`synth.asm` le fait boucler sur le canal 0 avec `SPU_SoundLoopStart` à 0 (un passage d'un morceau en boucle se raccorde à
son propre début). Le `Makefile` du dossier produit `obj/tune.wav`, puis lance `v32as --build-scripts` et `./Make.sh`
(`make` ; sans `MEDIAtoVIRCON`, `make MEDIA_WAV='v32tone render tune.tone theme obj/tune.wav'`).

Vérifié dans v32sim (`--spu-trace`, rendu en audio) : la sortie de la cartouche est la même, échantillon pour échantillon,
que ce soit le synthétiseur ou l'enregistrement qui joue, et identique à celle des versions v32cc, v32c++, v32lua et
V32BASIC de l'exemple.

### Ce que coûte chacun

| | V32SYNTH | enregistré |
|---|---|---|
| le morceau | 3 000 octets de notes | 2 419 632 octets (13,72 s) |
| les formes d'onde | 21 600 octets (dont 16 400 pour `noise`) | aucune |
| la cartouche, avec l'un ou l'autre | 30 244 octets | environ 2,42 Mo |
| processeur par trame (`v32sim --frame-stats`) | environ 520 cycles (0,2 % de 250 000) | rien : le SPU le joue |
| changer le tempo, les instruments | modifier le `.tone` | le réenregistrer |
| le rendu possible | chiptune et sons doux : les formes d'onde fournies | n'importe quoi |

Environ **80 fois plus petit**, et un morceau plus long n'ajoute que ses notes. Le prix, ce sont quelques centaines de
cycles par trame et le son lui-même ; un jeu peut garder des enregistrements pour ce qui doit sonner réel, sur les canaux 0
à 3.

### MIDI

`MEDIAtoVIRCON song.mid` écrit `song.tone` (morceau `main`) à partir d'un fichier MIDI standard : les notes sont arrondies
à une grille (`--grid`, 16 = doubles croches), les accords répartis sur plusieurs canaux (`--voices`, au plus 8), et un
instrument de départ est tiré du programme General MIDI de chaque note, le canal de batterie devenant grosse caisse, caisse
claire, charleston et tom. Modifiez-le, puis passez-le à `%tone`.

## Assembler le tout

Depuis `examples/ch10-sound` :

```sh
$ python3 make_assets.py                  # facultatif : les trois WAV sont versionnés
$ v32as --build-scripts -o obj/sound.vbin sound.asm && ./Make.sh
$ v32sim -B StandardBios.v32 bin/sound.v32
```

Dans une exécution sans affichage, comme ici, les carrés des canaux et le compteur de position sont tout ce que vous avez ;
lancez-le dans une fenêtre avec l'audio pour l'entendre. Idées à essayer :

* Mettez `LOOP_START` à 0 et voyez (et entendez) l'introduction se répéter ; ou donnez à la boucle une fin avant le dernier
  échantillon avec `SPU_SoundLoopEnd`.
* Rendez les effets **sensibles à la priorité** : volez le canal dont la position est la plus élevée (le son le plus ancien)
  plutôt qu'à tour de rôle.
* Ajoutez un **fondu de sortie** : baissez `SPU_ChannelVolume` d'un petit pas par trame, puis faites Stop à 0 (le même
  motif que `FADE_TO` au chapitre 8).
* Jouez un bruit de pas sur **minuterie**, toutes les 20 trames tant que Right est maintenu (le chapitre 9 et les
  minuteries du chapitre 7 ensemble).

Le chapitre sur le son clôt la moitié *moteur* de la série. Le [chapitre 11](11-tutorial-pong.fr.md) construit le premier
jeu complet avec la boucle, les graphismes, les entrées et le son dont vous disposez maintenant.

---

← [9. Entrées](09-input.fr.md) · [Index](README.fr.md) · [11. Tutoriel : Pong](11-tutorial-pong.fr.md) →
