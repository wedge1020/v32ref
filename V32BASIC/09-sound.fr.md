[English](09-sound.md) | [Español](09-sound.es.md) | **Français**

# 9. Son

La puce sonore de la console joue des sons enregistrés provenant de la cartouche, jusqu'à 16 à la fois. V32BASIC désigne un fichier WAV avec `SOUNDFILE`, le joue avec `PLAYSOUND`, et contrôle les 16 canaux avec une poignée d'instructions. La musique et les effets sont des fichiers WAV, comme dans la plupart des jeux de console ; `PLAY` et `SOUND` de QBasic sont là aussi, sous la forme d'une seule onde carrée sur le canal 3 (il faut V32BASIC `20261221-dev` ou plus récent). La fin du chapitre montre l'autre approche, la [musique écrite en notes](#la-musique-en-notes--v32synth) et jouée par V32SYNTH, pour une petite fraction de l'espace de la cartouche.

L'exemple est [examples/ch09-sound/sound.bas](examples/ch09-sound/sound.bas) : la musique sur un canal à elle, les effets sur n'importe quel canal libre, et les 16 canaux dessinés sous forme de cases qui s'allument pendant qu'ils jouent. Un second exemple, [examples/ch09-sound/synth/](examples/ch09-sound/synth/), joue le même air sous forme de notes et sous forme d'enregistrement.

![Une ligne de commandes, le volume à 100 %, et seize cases numérotées de 0 à 15 : la case 0 en vert (un effet en cours), la case 15 en ambre (la musique, en pause)](images/ch09-sound.png)

## Sommaire

- [Fichiers sonores](#fichiers-sonores)
- [Jouer un son](#jouer-un-son)
- [Canaux](#canaux)
  - [Les effets sur n'importe quel canal libre](#les-effets-sur-nimporte-quel-canal-libre)
  - [Un canal à soi](#un-canal-à-soi)
- [Musique](#musique)
- [Pause, reprise, arrêt](#pause-reprise-arrêt)
- [Volume et vitesse](#volume-et-vitesse)
- [Ce que fait un canal](#ce-que-fait-un-canal)
- [Petites touches](#petites-touches)
- [La musique en notes : V32SYNTH](#la-musique-en-notes--v32synth)
- [Produire les fichiers WAV](#produire-les-fichiers-wav)

## Fichiers sonores

```basic
CONST SNDTHEME = SOUNDFILE("assets/theme.wav")      ' les sons sont numérotés dans l'ordre où ils sont nommés :
CONST SNDSHOOT = SOUNDFILE("assets/shoot.wav")      ' 0, 1, 2
CONST SNDBOOM = SOUNDFILE("assets/boom.wav")
```

`SOUNDFILE("file.wav")` place le son dans la cartouche et vaut son numéro, fixé au moment de la traduction du programme, comme `TEXTURE` : le premier fichier nommé porte le numéro 0. Une cartouche peut contenir 1024 sons. La compilation convertit chaque WAV en `.vsnd` ([chapitre 4](04-the-build-pipeline.fr.md#la-définition-de-la-cartouche)). Le numéro -1 désigne le bip propre à la console, que joue `BEEP`.

## Jouer un son

`PLAYSOUND snd[, channel][, volume][, speed][, loop]` lance un son depuis son début. Tout ce qui suit le son peut être omis, ou laissé vide entre des virgules :

```basic
PLAYSOUND SNDSHOOT                          ' sur un canal libre, tel qu'enregistré
PLAYSOUND SNDSHOOT, , .4                    ' un canal libre, à 40 % du volume
PLAYSOUND SNDTHEME, MUSIC, .7, 1, 1         ' canal 15, volume à 70 %, vitesse normale, en boucle
```

| Argument | Défaut | Signification |
|---|---|---|
| `channel` | le premier canal arrêté | 0 à 15 ; -1 revient à l'omettre |
| `volume` | 1 | 0 est silencieux, 1 tel qu'enregistré, 2 deux fois plus fort |
| `speed` | 1 | 2 est deux fois plus rapide et une octave plus haut, 0.5 deux fois plus lent et une octave plus bas |
| `loop` | 0 | non nul : recommencer à la fin, jusqu'à l'arrêt |

`PLAYSOUND` rend la main immédiatement ; le son est joué pendant que le jeu continue.

## Canaux

Un canal joue un son à la fois. Il y en a 16, numérotés de 0 à 15.

### Les effets sur n'importe quel canal libre

Sans canal précisé, `PLAYSOUND` prend le premier canal arrêté. Les effets brefs qui peuvent se chevaucher (tirs, explosions) fonctionnent ainsi : deux tirs rapprochés sont joués sur deux canaux, et on les entend tous deux jusqu'au bout. Si les 16 sont occupés, le son n'est pas joué, ce qui signifie en pratique qu'un moment bruyant perd un effet que personne n'aurait entendu.

### Un canal à soi

Avec un canal précisé, le son est joué sur ce canal, et ce qui y était joué s'arrête d'abord. C'est le bon choix pour :

- **La musique**, qui ne doit jamais être coupée par un effet : donnez-lui un canal et tenez les effets à l'écart.
- **Les effets qui doivent redémarrer plutôt que s'empiler** : un coup de raquette dans Pong, joué sur son propre canal, coupe le coup précédent. Vingt coups lors d'un long échange donnent alors un son à la fois, et non vingt.

Pong donne un canal à chaque type d'effet ; Snake en donne un à « manger », à « tourner » et à chacun des deux événements :

```basic
CONST CHHIT = 0, CHWALL = 1, CHSCORE = 2
...
PLAYSOUND SNDHIT, CHHIT, .7, 1 + .06 * RandomSigned!
```

## Musique

La musique est un WAV qui boucle, sur un canal à lui :

```basic
CONST MUSIC = 15                    ' le canal propre à la musique : les effets ne le prennent jamais pendant qu'elle joue
PLAYSOUND SNDTHEME, MUSIC, .7, 1, 1             ' canal 15, volume 0.7, vitesse 1, en boucle
```

Les effets sans canal prennent le premier canal *arrêté*, en comptant à partir de 0 : le canal de la musique est donc à l'abri d'eux tant qu'elle joue ou qu'elle est en pause. Utiliser le dernier canal tient la musique hors de leur chemin même dans ce cas. Une boucle recommence au premier échantillon : un fichier de musique doit donc être découpé de façon que sa fin s'enchaîne avec son début.

## Pause, reprise, arrêt

| Instruction | Un canal | Sans canal : les 16 |
|---|---|---|
| `PAUSESOUND [ch]` | le fige là où il en est | fige tout |
| `RESUMESOUND [ch]` | reprend à partir de là | reprend tout ce qui est en pause |
| `STOPSOUND [ch]` | l'arrête ; il redevient libre | silence |

L'écran de pause d'un jeu met la musique en pause puis la reprend, plutôt que de l'arrêter, pour qu'elle reparte de la même note :

```basic
IF PADPRESSED(BX) THEN
    IF SOUNDSTATE(MUSIC) = 2 THEN PAUSESOUND MUSIC ELSE RESUMESOUND MUSIC
END IF
```

## Volume et vitesse

- `SOUNDVOLUME v` règle le volume de l'ensemble, de 0 à 2 (le réglage de volume d'un jeu). `SOUNDVOLUME v, ch` règle celui d'un canal, ce qui permet de faire disparaître une musique en fondu : baissez-le un peu à chaque trame.
- `SOUNDSPEED s, ch` modifie la vitesse d'un canal pendant qu'il joue : un moteur qui monte avec la vitesse d'une voiture, ou une musique qui accélère pendant les dix dernières secondes.

Les boutons L et R de l'exemple modifient le volume de l'ensemble par pas de 10 % :

```basic
IF PADPRESSED(BL) AND volume! > .1 THEN volume! = volume! - .1: SOUNDVOLUME volume!
IF PADPRESSED(BR) AND volume! < 2 THEN volume! = volume! + .1: SOUNDVOLUME volume!
```

## Ce que fait un canal

`SOUNDSTATE(ch)` vaut 0 quand le canal est arrêté, 1 quand il est en pause, 2 quand il joue. Un son terminé (et qui ne boucle pas) est arrêté. L'exemple dessine les 16 états sous forme de cases :

```basic
FOR ch = 0 TO 15
    SELECT CASE SOUNDSTATE(ch)          ' 0 arrêté, 1 en pause, 2 en cours
    CASE 0: c = colStopped
    CASE 1: c = colPaused
    CASE ELSE: c = colPlaying
    END SELECT
    LINE (20 + ch * 38, 120)-(20 + ch * 38 + 32, 160), c, BF
NEXT
```

Un jeu s'en sert pour attendre la fin d'un son (« la fanfare est terminée : afficher le menu ») ou pour éviter de lancer deux fois la même chose.

## Petites touches

Le même effet entendu vingt fois sonne mécanique. Le jouer un peu plus vite ou un peu plus lentement à chaque fois, de quelques pour cent, donne l'impression de vingt coups différents :

```basic
' un nombre aléatoire de -1 à 1
FUNCTION RandomSigned!
    RandomSigned! = RND * 2 - 1
END FUNCTION

PLAYSOUND SNDBOOM, , .6, .8 + RND * .4              ' de 80 % à 120 % de la vitesse
PLAYSOUND SNDHIT, CHHIT, .7, 1 + .06 * RandomSigned!  ' à 6 % près
```

Gardez les effets en dessous de 1 (la plupart des jeux utilisent de 0,4 à 0,8), pour que plusieurs à la fois ne saturent pas, et la musique encore un peu plus bas.

## La musique en notes : V32SYNTH

Le `PLAY "o3 l8 c e g"` de QBasic jouait une musique écrite en notes, dans un petit langage appelé MML. Le `PLAY` de V32BASIC joue cela aussi, sur une seule voix ; pour des instruments et plusieurs voix, il y a **V32SYNTH**, un petit synthétiseur partagé par tous les outils v32. Vous écrivez la musique dans un fichier texte, un fichier `.tone`, dans le même genre de MML ; V32BASIC le transforme en une table de notes dans la cartouche plus un court son en boucle par forme d'onde, et le synthétiseur joue les notes sur les canaux 4 à 15 pendant que votre programme s'exécute. C'est important parce qu'un morceau enregistré coûte beaucoup de place dans la cartouche (la dernière section donne les chiffres), alors que les notes ne coûtent presque rien.

L'exemple est [examples/ch09-sound/synth/](examples/ch09-sound/synth/) : un même air joué de deux façons, sous forme de notes V32SYNTH et sous forme d'un enregistrement réalisé à partir du même fichier, A permettant de passer de l'un à l'autre pour entendre qu'ils correspondent.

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

Un **instrument** est une forme d'onde (`sine`, `triangle`, `nestri`, `saw`, `square`, `pulse25`, `pulse12`, `noise`, `pnoise`, et depuis V32BASIC `20261219-dev` huit plus douces, `epiano`, `organ`, `strings`, `reed`, `flute`, `brass`, `marimba` et `choir`), un volume et une enveloppe : `adsr=1,8,0.6,8` monte en 1 trame, redescend en 8 trames jusqu'à 60 %, se maintient, puis s'éteint en 8 trames à la fin de la note. Un **song** (morceau) comporte jusqu'à huit lignes de canal jouées ensemble, en MML comme dans `PLAY` : `c d e f g a b` sont des notes, `8` une croche, `o5` une octave, `>` et `<` montent et descendent d'une octave, `l8` est la durée des notes qui suivent, `[ ... ]2` une répétition. Un **sfx** est un court morceau joué par-dessus la musique. Le format complet est décrit dans les documents V32SYNTH des outils v32 (`docs/SYNTH.md` avec v32cc).

### '$TONE et les instructions SYNTH

```basic
'$TONE: 'tune.tone'
theme = TONE("theme")                   ' un morceau, un effet ou un instrument, par son nom
SYNTHPLAY theme                         ' le morceau, sur les voix de musique
DO
    IF PADPRESSED(BB) THEN SYNTHSFX TONE("coin")     ' un effet, par-dessus la musique
    ' ... dessin ...
    VSYNC                               ' le synthétiseur avance d'un pas par trame
LOOP
```

`'$TONE` lit le fichier au moment de la traduction du programme (une faute dans ce fichier est une erreur qui nomme le fichier `.tone` et la ligne) et écrit à côté les formes d'onde sous forme de fichiers WAV, qui deviennent des sons de la cartouche comme n'importe quel `SOUNDFILE`. `TONE("name")` donne un morceau, un effet ou un instrument sous forme de numéro. `SYNTHPLAY` lance un morceau (celui en cours s'arrête), `SYNTHSFX` un effet (plusieurs peuvent se chevaucher), `SYNTHSTOP` arrête la musique, `SYNTHPLAYING` vaut -1 tant qu'elle joue, `SYNTHVOLUME` règle le volume de 0 à 15 (`SYNTHVOLUME level, 1` pour les seules voix de la musique et `, 2` pour les effets ; `SYNTHVOICEVOLUME voice, level` pour une voix), et `SYNTHNOTE voice, instrument, note` joue une note depuis le programme. Le synthétiseur avance d'une trame à chaque `VSYNC` (ainsi qu'à `SLEEP`, `INPUT` et `END`) : une boucle sans `VSYNC` fige la musique.

Le synthétiseur utilise les **canaux 4 à 15**. Quand le programme contient un `'$TONE`, `PLAYSOUND` sans canal choisit parmi 0 à 3, et `STOPSOUND`, `PAUSESOUND` et `RESUMESOUND` sans canal agissent sur ces quatre-là, si bien que vos sons et les notes du synthétiseur ne se rencontrent jamais. Un son que vous placez vous-même sur un canal doit lui aussi être sur 0 à 3 : l'exemple joue son enregistrement sur le canal 0.

### Le même air, enregistré

L'enregistrement provient du même fichier. `MEDIAtoVIRCON`, l'outil qui convertit images et fichiers WAV pour la cartouche, joue aussi les fichiers `.tone`, et ce qu'il écrit est exactement ce que joue le synthétiseur :

```sh
$ MEDIAtoVIRCON -o obj/tune.wav tune.tone          # le premier morceau, joué une fois : 13,72 secondes
$ MEDIAtoVIRCON --song theme --loops 2 -o long.wav tune.tone
```

`synth.bas` le nomme avec `SOUNDFILE("obj/tune.wav")` et le joue en boucle sur le canal 0. Le dossier contient un `Makefile` qui produit d'abord `obj/tune.wav`, puis traduit et compile comme d'habitude : tapez `make` dans ce dossier. (Sans `MEDIAtoVIRCON`, le `v32tone` de v32lua produit le même fichier : `make MEDIA_WAV='v32tone render tune.tone theme obj/tune.wav'`.)

### Ce que coûte chacun

| | V32SYNTH | enregistré |
|---|---|---|
| le morceau | environ 3 Ko de notes | 2 419 632 octets (13,72 secondes) |
| les formes d'onde | 21 600 octets | aucune |
| la cartouche, avec l'un ou l'autre | 59 924 octets | environ 2,45 Mo |
| temps par trame | environ 1 200 cycles, 0,5 % d'une trame | aucun : la puce sonore s'en charge |
| changer le tempo ou un instrument | modifier le `.tone` | réenregistrer |
| à quoi cela peut ressembler | les formes d'onde intégrées : de la chiptune | n'importe quoi |

L'air synthétisé est environ **40 fois plus petit**, et un morceau plus long n'ajoute que ses notes. Son prix est un peu de temps à chaque trame et le son lui-même : des ondes carrées et du bruit, pas un orchestre. Un jeu peut avoir les deux : le synthétiseur pour la musique et les effets, un enregistrement sur les canaux 0 à 3 pour une voix ou un son qui doit être réel.

### À partir de MIDI

La musique composée dans un séquenceur peut être importée sous forme de fichier MIDI : `MEDIAtoVIRCON song.mid` écrit `song.tone` (son morceau s'appelle `main`), avec les notes arrondies à la double croche (`--grid 32` pour plus de finesse), les accords répartis sur les canaux, et un instrument de départ pour chaque partie. Modifiez les instruments à votre goût, puis chargez-le avec `'$TONE`.

## Produire les fichiers WAV

La console joue du son 16 bits à 44100 échantillons par seconde ; `wav2vircon` accepte des fichiers WAV dans ce format, mono ou stéréo. N'importe quel éditeur audio peut les exporter. Les exemples génèrent les leurs avec un court script Python (`make_assets.py` dans [examples/pong/](examples/pong/README.fr.md), [snake/](examples/snake/README.fr.md) et [scroller/](examples/scroller/README.fr.md)), qui construit chaque son à partir de tonalités et de bruit, si bien que chaque son peut être modifié en changeant un nombre. Les sons de ce chapitre sont ceux du scroller.

Le coût du son pour le programme est faible : `PLAYSOUND` représente quelques écritures dans la puce sonore, et la puce fait le reste. Le coût pour la cartouche est la taille : la console stocke chaque son en stéréo 16 bits à 44100 échantillons par seconde, soit 176 400 octets par seconde même quand le WAV était mono, si bien qu'un long morceau de musique occupe l'essentiel d'une cartouche. Les boucles courtes sont la manière de faire de la console, ou les [notes](#la-musique-en-notes--v32synth) : le morceau de 13,7 secondes de l'exemple V32SYNTH pèse 2 419 632 octets enregistré, et environ 3 Ko sous forme de notes.

---

← [8. Entrées](08-input.fr.md) · [Index](README.fr.md) · [10. Tutoriel : Pong](10-tutorial-pong.fr.md) →
