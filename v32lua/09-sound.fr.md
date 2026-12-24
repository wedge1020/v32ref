[English](09-sound.md) | [Español](09-sound.es.md) | **Français**

# 9. Le son

Vircon32 joue de l'audio échantillonné : vous lui donnez des enregistrements (fichiers WAV), et une
puce sonore, le **SPU**, en mixe jusqu'à 16 à la fois, chacun sur son propre
canal, avec son propre volume et sa propre vitesse de lecture. Il n'y a ni synthétiseur
ni tracker ; la musique n'est qu'un long enregistrement, en général joué en boucle. v32lua
enveloppe la puce dans deux petits espaces de noms, `music.*` et `sfx.*`, et
expose aussi les ports bruts pour quand vous avez besoin d'un contrôle total.

Ce chapitre couvre le modèle du SPU, la préparation et l'enregistrement des sons,
l'API `music`/`sfx` et ses conventions de canaux, les boucles et les points
de boucle, le volume et la hauteur, l'interface des ports bruts, y compris les règles d'ordre
d'écriture qui rendent les erreurs faciles, et V32SYNTH, un petit synthétiseur de tons
logiciel qui joue de la musique écrite sous forme de notes pour une fraction de
la place qu'occuperait un enregistrement dans la cartouche.

Ce document décrit v32lua `20261224-dev`.

## Sommaire

- [Le modèle du SPU](#le-modèle-du-spu)
- [Enregistrer des sons : --#sound](#enregistrer-des-sons----sound)
- [Préparer les fichiers WAV](#préparer-les-fichiers-wav)
- [music.* et sfx.*](#music-et-sfx)
- [Les canaux et à qui ils appartiennent](#les-canaux-et-à-qui-ils-appartiennent)
- [Boucles et points de boucle](#boucles-et-points-de-boucle)
- [Volume et vitesse](#volume-et-vitesse)
- [Pause, arrêt et état de lecture](#pause-arrêt-et-état-de-lecture)
- [Les ports bruts du SPU](#les-ports-bruts-du-spu)
- [La bibliothèque d'aide audio](#la-bibliothèque-daide-audio)
- [De la musique avec V32SYNTH](#de-la-musique-avec-v32synth)
- [Assembler le tout](#assembler-le-tout)

## Le modèle du SPU

(Détails matériels : [SPU](../asmref.fr.md#spu) dans la référence.)

* Les **sons** sont les ressources : jusqu'à 1024 par cartouche, chacun étant une suite
  d'**échantillons** (16 bits, stéréo, 44 100 échantillons par seconde). Les sons vivent dans
  la cartouche, pas en RAM.
* Les **canaux** sont les lecteurs : il y en a **16**. Un canal reçoit
  un son à la fois et a ses propres volume, vitesse, drapeau de boucle et
  position. Tous les canaux actifs sont mixés ensemble.
* Le **volume global** (`ioports.spu.volume`, de 0 à 2) met à l'échelle le mixage final.
  L'intensité d'un canal est son propre volume (de 0 à 8) multiplié par le volume global.
* Les longueurs et les positions se comptent en **échantillons** ; un son de 44 100
  échantillons dure donc une seconde, et une trame fait 735 échantillons.
* **Le son est produit une trame à la fois**, au début de chaque trame.
  Les commandes que vous envoyez pendant une trame sont entendues à partir de la suivante. Il n'y a
  jamais besoin de les caler à l'échantillon près.
* Un son non bouclé qui atteint sa fin laisse le canal **arrêté**,
  à la position 0, prêt à être réutilisé.

```mermaid
flowchart LR
    A["laser.wav<br/>(16 bits stéréo, 44,1 kHz)"] -->|wav2vircon| B["laser.vsnd"]
    B -->|"packrom, depuis le XML"| C["son N<br/>dans la cartouche"]
    C -->|"sfx.play(LASER)<br/>music.play(THEME, 0, true)"| D["canal 0..15"]
    D --> E["mixage x volume global"]
```

## Enregistrer des sons : --#sound

```lua
--#sound BLIP  "assets/blip.wav"
--#sound THEME "assets/theme.wav"
```

Chaque `--#sound NAME "path"` ajoute le son au XML de la cartouche et
crée la globale `NAME` contenant son numéro de son (0 pour le premier, 1 pour
le suivant, dans l'ordre du source). Les scripts de compilation convertissent le WAV en
fichier `.vsnd` que nomme le XML avec `wav2vircon` (chapitre 4) ; à la main :

```sh
wav2vircon assets/blip.wav -o obj/blip.vsnd
```

Un son dans un autre format (MP3, Ogg, FLAC, ...) peut être nommé directement :
les scripts de compilation le convertissent avec le convertisseur communautaire
[MEDIAtoVIRCON](04-build-pipeline.fr.md#autres-formats-de-médias--mediatovircon).

Pour le compilateur, les noms sont des constantes connues à la compilation :
`music.play(THEME, 0)` avec un canal littéral se compile en une séquence
`OUT` linéaire, sans recherche à l'exécution. (Ne réaffectez pas un
nom de son, et ne l'utilisez pas comme variable de boucle ni comme paramètre ; le compilateur se
rabat alors sur le chemin dynamique, plus lent.)

## Préparer les fichiers WAV

La cible sûre, et ce que la documentation de v32lua indique que `wav2vircon`
attend, est le **PCM 16 bits, stéréo, 44 100 Hz**. D'autres formats peuvent être
acceptés par le convertisseur (l'une des démos de v32lua lui fournit de l'audio
à 48 kHz), et une fréquence incorrecte qui n'est
pas rééchantillonnée se joue à la mauvaise hauteur et à la mauvaise vitesse ; préférez donc une
conversion propre.

Avec `ffmpeg` :

```sh
ffmpeg -i music.mp3 -ar 44100 -ac 2 -c:a pcm_s16le theme.wav
```

ou dans Audacity (réglez la fréquence du projet sur 44100 Hz, puis File > Export >
WAV, signed 16-bit PCM).

Remarques pratiques :

* **La taille s'accumule.** Une minute d'audio stéréo 16 bits à 44,1 kHz fait environ
  10 Mo. Les limites de la cartouche sont généreuses (jusqu'à 1024 sons, environ 268 millions
  d'échantillons au total), mais une longue musique fait une grosse ROM. Coupez les silences, et
  envisagez des boucles plus courtes.
* **Commencez et finissez à zéro.** Un son qui commence ou finit loin de la
  ligne du zéro produit un clic. Faites un fondu sur les premières et dernières millisecondes, et faites
  commencer et finir les boucles sur un silence ou sur des points de forme d'onde concordants.
* **Les effets sonores doivent être courts** (0,1 à 1 s) et normalisés, pour que vous
  régliez l'intensité avec le volume, et non en réexportant.
* Sources **mono** : par prudence, exportez-les en fichiers à 2 canaux avec le
  même signal des deux côtés, car le convertisseur est documenté pour la stéréo.

### Un son de test avec la seule bibliothèque standard

Pratique pour vérifier la chaîne avant d'avoir du vrai audio. Ce script écrit un
bip de 0,125 seconde à 880 Hz :

```python
import math, struct, wave

RATE = 44100
n = RATE // 8                                   # 0,125 s d'échantillons
with wave.open("beep.wav", "wb") as w:
    w.setnchannels(2)                           # stéréo
    w.setsampwidth(2)                           # 16 bits
    w.setframerate(RATE)
    frames = bytearray()
    for i in range(n):
        env = min(1.0, i / 200, (n - i) / 800)  # court fondu d'entrée/de sortie : pas de clics
        s = int(12000 * env * math.sin(2 * math.pi * 880 * i / RATE))
        frames += struct.pack("<hh", s, s)      # gauche, droite
    w.writeframes(bytes(frames))
```

L'exemple de ce chapitre a un générateur plus complet
([`make_assets.py`](examples/ch09-sound/make_assets.py)) qui écrit un
bip, une « pièce » à deux tons et un arpège d'une seconde joué en boucle.

## music.* et sfx.*

Deux espaces de noms couvrent presque tout l'audio d'un jeu. La différence est une
*convention* sur les canaux, et rien dans le matériel : la musique reçoit
le canal 0 et boucle ; les effets se partagent les canaux 1 à 15 et ne bouclent jamais.

```text
music.play(SOUND [, CHANNEL [, LOOP [, VOL [, START]]]])  -> channel used
music.pause  ([CHANNEL])
music.resume ([CHANNEL])
music.stop   ([CHANNEL])
music.playing([CHANNEL])                                  -> boolean
music.volume (VOL [, CHANNEL])

sfx.play(SOUND [, CHANNEL [, VOL [, SPEED]]])             -> channel used
sfx.stop([CHANNEL])
sfx.volume(VOL [, CHANNEL])
```

| Argument | Défaut | Signification |
|---|---|---|
| `SOUND` | obligatoire | Un nom `--#sound` (ou un numéro de son) |
| `CHANNEL` | `music` : 0. `sfx` : le suivant parmi 1 à 15 | 0 à 15 |
| `LOOP` | false | `music.play` seulement : recommencer quand la fin est atteinte |
| `VOL` | 1.0 | Volume du canal, de 0 à 8 (1.0 = le niveau propre de l'enregistrement) |
| `START` | début | `music.play` seulement : position de départ, en échantillons |
| `SPEED` | 1.0 | `sfx.play` seulement : vitesse de lecture (hauteur), voir plus bas |

Exemples :

```lua
music.play(THEME, 0, true)               -- musique en boucle sur le canal 0
music.play(THEME, 0, true, 0.6)          -- ... à 60 % du volume
music.play(THEME, 0, true, 1.0, 44100)   -- ... en commençant 1 s après le début du son

sfx.play(BLIP)                           -- un effet sur le canal libre suivant
sfx.play(HIT, nil, 0.8)                  -- à 80 % du volume (nil = canal par défaut)
sfx.play(HIT, nil, 1.0, 1.5)             -- ... une quinte plus haut (vitesse 1.5)
```

Détails :

* `music.play` et `sfx.play` renvoient le canal qu'elles ont utilisé.
* `sfx.play()` sans canal fait **tourner à tour de rôle les canaux 1 à
  15**, si bien qu'un effet ne coupe jamais la musique. Le curseur avance à chaque
  fois au lieu de chercher un canal libre, ce qui garde l'appel
  peu coûteux ; si plus de 15 effets se chevauchent, c'est le plus ancien qui est remplacé.
  Pour les effets qui ne doivent pas être interrompus, donnez-leur un canal fixe.
* `sfx` ne boucle jamais. Un effet soutenu (le ronronnement d'un moteur), c'est
  `music.play(ENGINE, 3, true)` sur un canal qui vous appartient.
* `sfx.stop()` sans argument n'arrête que les canaux 1 à 15 ; il ne fait pas
  taire la musique. Pour tout arrêter, utilisez `ioports.spu.cmd("stopall")`.
* `music.resume()` sans argument reprend **tous** les canaux en pause. Avec un
  numéro de canal, il n'agit que si ce canal est *en pause* (il ne redémarre jamais
  un canal arrêté et ne rembobine jamais un canal en lecture).
* `music.playing(ch)` interroge le matériel et renvoie un vrai booléen.
* Si tous les arguments sont connus à la compilation, l'appel devient une courte
  séquence fixe d'écritures de ports. Avec un argument variable, il appelle une petite
  routine d'exécution, ce qui convient très bien ; le résultat est le même.

**Alias.** Si vous préférez des noms courts, `play = music.play` déclare un
alias de compilation : les appels `play(...)` qui suivent se compilent exactement comme
`music.play(...)`, sans coût à l'exécution. Un alias est un *nom*, pas une
valeur (vous ne pouvez pas le mettre dans une table ni le passer à une fonction), et il
s'applique à tout le programme. Les appels qui acceptent un alias sont `music.play`,
`.pause`, `.resume`, `.stop`, `.playing`, `.volume` et `sfx.play`,
`.stop`, `.volume`.

## Les canaux et à qui ils appartiennent

Le matériel a 16 canaux identiques. `music` et `sfx` gardent la trace des
canaux sur lesquels chacun a joué en dernier (un masque de 16 bits chacun), et rien
d'autre ; cela ne compte que pour les appels de volume sans canal :

```lua
music.play(THEME, 0, true)     -- le canal 0 appartient désormais à « music »
sfx.play(BLIP)                 -- un canal parmi 1..15 appartient désormais à « sfx »

sfx.volume(0.3)                -- baisse seulement les canaux qu'a utilisés sfx
music.volume(0.5)              -- ne change que les canaux de music
music.volume(1.0, 0)           -- le canal 0 précisément
sfx.volume(0.0, -1)            -- -1 = le volume global : coupe tout
```

| Appel | Signification |
|---|---|
| `music.volume(v)` | Tous les canaux sur lesquels *music* a joué |
| `music.volume(v, n)` | Le canal `n` (0 à 15) seulement |
| `music.volume(v, -1)` | Le volume global (`ioports.spu.volume`, borné de 0 à 2) |

`sfx.volume` se comporte de même vis-à-vis des canaux de sfx. Jouer sur un
canal le réserve à cet espace de noms (et le libère de l'autre).
Tant que rien n'a été joué, `music.volume(v)` sans canal ne fait rien.

Un plan raisonnable pour un jeu : la musique sur le canal 0, les effets via
`sfx.play`, un ou deux canaux spéciaux (un moteur, un sifflement de charge) dotés de
numéros fixes de 1 à 15 via `music.play(SND, n, true)` et tenus à l'écart du
tour de rôle par convention.

## Boucles et points de boucle

Un son boucle si le drapeau de boucle du canal est activé. `music.play(S, ch, true)`
le fait pour vous. Par défaut, la boucle couvre **tout le son** (début de boucle
0, fin de boucle au dernier échantillon), ce qui convient pour un enregistrement conçu pour
boucler.

Pour un morceau avec une introduction jouée une fois et un corps qui se répète, fixez les
**points de boucle** du son, en échantillons, avant de le jouer :

```lua
ioports.spu.sound = THEME                       -- sélectionner le SON à configurer
ioports.spu.loopstart = 88200                   -- 2 s d'introduction, puis répéter à partir d'ici
ioports.spu.loopend = ioports.spu.length - 1    -- ... jusqu'au dernier échantillon
music.play(THEME, 0, true)
```

Les points de boucle appartiennent au son, pas au canal, et persistent jusqu'à ce que vous
les changiez. Ce sont des indices d'échantillons inclus, et une boucle exige
`loopend > loopstart` pour prendre effet. `ioports.spu.length` est la longueur du son
sélectionné, en échantillons.

Pourquoi une fonction Lua vaut parfois mieux que les ports bruts : la commande `Play`
du matériel **écrase le drapeau de boucle du canal** avec la propriété `soundloop`
du son lui-même (fausse sauf si vous fixez `ioports.spu.soundloop = true`
pour ce son) et réinitialise la position, donc un drapeau que vous écrivez *avant*
`Play` est perdu. `music.play` gère cela en écrivant le drapeau de boucle *après*
la commande de lecture. Si vous pilotez la puce vous-même, vous devez faire de même (voir
[les ports bruts](#les-ports-bruts-du-spu)).

## Volume et vitesse

* **Volume.** `VOL` dans `music.play` / `sfx.play`, `music.volume`,
  `sfx.volume`. 1.0 est l'enregistrement tel qu'il a été enregistré ; les valeurs au-dessus de 1 amplifient
  (jusqu'à 8 par canal), en dessous de 1 atténuent, et 0 coupe le son. Le
  `ioports.spu.volume` global multiplie le tout et va de 0 à 2.
* **Vitesse.** `sfx.play(..., SPEED)` ou `ioports.spu.chanspeed`. La
  vitesse de lecture multiplie à la fois le débit et la **hauteur** : 2.0 joue une
  octave plus haut et deux fois plus vite (deux fois moins longtemps), 0.5 une octave plus bas et
  deux fois moins vite. La plage va de 0 à 128. Comme un demi-ton est un rapport de
  2^(1/12), une fonction de hauteur tient en une ligne :

```lua
local function pitch(semitones) return 2 ^ (semitones / 12) end

sfx.play(HIT, nil, 1.0, pitch(7))        -- une quinte juste au-dessus
sfx.play(HIT, nil, 1.0, pitch(-12))      -- une octave en dessous
```

Faire légèrement varier la vitesse à chaque lecture (`0.95 + math.random() * 0.1`)
supprime gratuitement l'effet « mitraillette » d'un effet répété à l'identique.

`music.play` n'a pas d'argument de vitesse. Pour changer la vitesse d'un canal en cours de lecture,
ou ralentir la musique à la fin de la partie, écrivez directement le port :

```lua
ioports.spu.channel = 0
ioports.spu.chanspeed = 0.5
```

Un **fondu de sortie** est un volume que vous diminuez à chaque trame :

```lua
local fade = 1.0
function game_loop()
    if fade > 0 then
        fade = fade - 0.01                 -- environ 1,7 s pour passer de 1.0 à 0
        if fade < 0 then fade = 0; music.stop() end
        music.volume(fade, 0)
    end
end
```

## Pause, arrêt et état de lecture

| Vous voulez | Appel |
|---|---|
| Mettre un canal en pause | `music.pause(ch)` |
| Reprendre un canal | `music.resume(ch)` (seulement s'il est en pause) |
| Tout mettre en pause, par ex. pour un écran de pause | `ioports.spu.cmd("pauseall")` |
| Tout reprendre | `ioports.spu.cmd("resumeall")` |
| Arrêter un canal (rembobine) | `music.stop(ch)` |
| Arrêter tous les effets, garder la musique | `sfx.stop()` |
| Arrêter tous les canaux | `ioports.spu.cmd("stopall")` |
| Le canal 0 est-il en lecture ? | `music.playing(0)` |

L'état d'un canal vaut `0x40` arrêté, `0x41` en pause, `0x42` en lecture ; il se lit
avec `ioports.spu.channel = n` puis `ioports.spu.state`.

> [!TIP]
> **Interrogez le matériel, pas un drapeau.** Un bouton de pause construit sur votre propre
> variable `paused = not paused` se désynchronise dès qu'un son se termine
> de lui-même. Basculez plutôt d'après `music.playing(0)` :
>
> ```lua
> if btnp(4) then
>     if music.playing(0) then music.pause(0) else music.resume(0) end
> end
> ```

Une subtilité à connaître : mettre en pause un canal qui a déjà fini
le laisse « en pause » à la position 0, et une reprise ultérieure le *jouerait alors
depuis le début*. Si vous mettez en pause canal par canal un son qui a pu se terminer,
vérifiez d'abord `music.playing(ch)`. Et si quelque chose que vous avez « repris » redémarre
depuis le début, c'est que le canal était arrêté, pas en pause : typiquement un
son arrivé à sa fin parce que son drapeau de boucle a été perdu.

## Les ports bruts du SPU

Ce sont tous des intrinsèques (un seul `IN`/`OUT`), décrits dans l'
[API amont](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#ioportsspucmd--the-raw-escape-hatch)
et dans [api/native-api.md](api/native-api.fr.md) :

| Port | Accès | Type | Signification |
|---|---|---|---|
| `ioports.spu.volume` | L/É | flottant | Volume global, de 0 à 2 |
| `ioports.spu.channel` | L/É | entier | Canal sélectionné, de 0 à 15 (celui sur lequel agissent les ports `chan*` et `cmd()`) |
| `ioports.spu.sound` | L/É | entier | Son sélectionné (celui sur lequel agissent les ports de son) |
| `ioports.spu.length` | L | entier | Longueur du son sélectionné, en échantillons |
| `ioports.spu.soundloop` | L/É | booléen | Le drapeau de boucle par défaut du son sélectionné |
| `ioports.spu.loopstart`, `loopend` | L/É | entier | Points de boucle du son sélectionné |
| `ioports.spu.state` | L | entier | Canal sélectionné : 0x40, 0x41 ou 0x42 |
| `ioports.spu.chansound` | L/É | entier | Son assigné au canal sélectionné |
| `ioports.spu.chanvolume` | L/É | flottant | Volume du canal, de 0 à 8 |
| `ioports.spu.chanspeed` | L/É | flottant | Vitesse du canal, de 0 à 128 |
| `ioports.spu.chanloop` | L/É | booléen | Drapeau de boucle du canal |
| `ioports.spu.chanpos` | L/É | entier | Position du canal, en échantillons |
| `ioports.spu.cmd(mode)` | appel | | `"play"`, `"pause"`, `"stop"` agissent sur le canal sélectionné ; `"pauseall"`, `"resumeall"` (aussi écrit `"resume"`) et `"stopall"` (aussi `"allstop"`) agissent sur tous les canaux. Sans mode, c'est `"play"`. |

Il existe deux sortes de sélection : `channel` pour les ports de canal, `sound` pour les
ports de son. Oublier laquelle vous avez sélectionnée est l'erreur classique.

**La règle d'ordre d'écriture.** Trois comportements du matériel, tous silencieux quand
on les enfreint, définissent l'ordre correct pour démarrer un son sur un canal :

1. Un son ne peut être **assigné qu'à un canal arrêté** ; une assignation à
   un canal en lecture ou en pause est ignorée sans bruit.
2. La **commande `play` écrase le drapeau de boucle et la position du canal**
   (avec le drapeau de boucle du son et 0). Tout ce qui a été écrit avant est perdu.
3. Le drapeau de boucle et une position de départ s'écrivent donc **après** `play`.

```lua
local function raw_play(ch, snd, vol, speed, loop)
    ioports.spu.channel = ch
    ioports.spu.cmd("stop")              -- 1 : s'assurer qu'il est arrêté...
    ioports.spu.chansound = snd          -- ...puis assigner
    ioports.spu.chanvolume = vol
    ioports.spu.chanspeed = speed
    ioports.spu.cmd("play")
    ioports.spu.chanloop = loop          -- 3 : APRÈS play (l'écrire même s'il est faux)
    -- ioports.spu.chanpos = 44100       -- 3 : un positionnement se fait aussi après play
end
```

C'est exactement la séquence que `music.play` et `sfx.play` génèrent pour
vous, ce qui est la principale raison de les utiliser. Tournez-vous vers les ports bruts pour
ce qu'elles ne couvrent pas : fondus enchaînés, positionnement à l'échantillon près, points de boucle
par canal, lecture de la position pour un visualiseur.

Il n'existe pas non plus de commande matérielle « resume » pour un canal isolé :
`resume` est un `play` appliqué à un canal *en pause* (il continue sans
toucher à la position ni à la boucle), c'est pourquoi `music.resume(ch)` vérifie d'abord
l'état. Sur un canal en lecture, `play` relance la lecture depuis le début.

## La bibliothèque d'aide audio

[`lib/audio.lua`](https://github.com/wedge1020/v32lua/blob/main/lib/audio.lua)
(`--#include "audio.lua"`) est un portage du `audio.h` de la bibliothèque C de Vircon32.
C'est une fine surcouche « sélectionner, puis agir » sur les ports bruts, pour ceux
qui viennent du code C, et elle ne tient **pas** la comptabilité des canaux que
font `music`/`sfx`. Les éléments pratiques :

| Fonction | Rôle |
|---|---|
| `select_sound(id)`, `select_channel(id)` | Écrit les ports de sélection |
| `set_sound_loop(bool)`, `set_sound_loop_start(n)`, `set_sound_loop_end(n)` | Réglages de boucle du son sélectionné |
| `set_channel_volume(v)`, `set_channel_speed(s)`, `set_channel_position(n)`, `set_channel_loop(bool)` | Réglages du canal sélectionné (position et boucle **après** `play_channel`) |
| `assign_channel_sound(ch, snd)` | Sélectionne le canal, assigne le son (canaux arrêtés seulement) |
| `play_channel(ch)`, `pause_channel(ch)`, `stop_channel(ch)` | Commandes sur un seul canal |
| `pause_all_channels()`, `resume_all_channels()`, `stop_all_channels()` | Tous les canaux |
| `play_sound_in_channel(snd, ch)` | Sélectionne, assigne et joue |
| `play_sound(snd)` | Trouve le premier canal *arrêté* (de 0 à 15), y joue le son, renvoie le canal, ou -1 si tous sont occupés |
| `get_channel_state(ch)`, `get_channel_position(ch)`, `get_channel_speed(ch)` | Requêtes |
| `set_global_volume(v)`, `get_global_volume()` | `ioports.spu.volume` |

Elle définit aussi `sound_channels` (16) et les trois constantes d'état
`channel_stopped`, `channel_paused`, `channel_playing`. Notez que
`play_sound()` utilisera volontiers le canal 0 ; si vous utilisez aussi `music.play`,
réservez vous-même le canal 0 à la musique. Pour le code de jeu, `sfx.play()` est le
choix le moins coûteux sur un chemin critique.

## De la musique avec V32SYNTH

Ce chapitre a commencé en disant que le SPU n'a pas de synthétiseur : la musique est un long
enregistrement, et un enregistrement coûte 176 400 octets de cartouche par seconde.
**V32SYNTH** change la seconde moitié de ce constat. C'est un petit synthétiseur de tons,
partagé par tous les langages des outils v32, qui garde la musique sous forme de *notes* : vous
écrivez un fichier texte `.tone` (des instruments, et des morceaux en MML, le langage de notes
des vieux ordinateurs), le compilateur le transforme en une table de notes plus un
court son bouclé par forme d'onde, et un lecteur dans l'environnement d'exécution démarre et
infléchit ces sons sur les canaux 4 à 15 du SPU, une trame à la fois. Le SPU
fait toujours le mixage ; le synthétiseur ne fait que ce que font `sfx.play` et
`ioports.spu.chanspeed`, soixante fois par seconde.

[`examples/ch09-sound/synth/`](examples/ch09-sound/synth/) joue un même air
de deux façons, sous forme de notes V32SYNTH et sous forme d'enregistrement tiré du même fichier,
et A bascule de l'un à l'autre, pour que vous puissiez entendre qu'ils concordent et voir ce que
coûte chacun.

### Le fichier .tone

`tune.tone` contient sept instruments, un morceau de huit mesures qui boucle et deux
effets (abrégé ici) :

```text
tempo 140

instrument lead  wave=pulse25  vol=0.40 adsr=1,8,0.6,8 vibrato=0.15,6,14
instrument bass  wave=nestri   vol=0.60 adsr=0,4,0.8,3
instrument kick  wave=sine     vol=0.70 adsr=0,10,0,0 slide=-1.6 pitch=c3
instrument hat   wave=noise    vol=0.15 adsr=0,3,0,0 pitch=c8

song theme loop
1: @lead o5 l8 e g >c4< b g e d | c d e g a4 g e | f a >c4< a f e d | d e f g b4 a g
3: @bass o2 l8 [[c c >c< c]2 [a a >a< a]2 [f f >f< f]2 [g g >g< g]2]2
4: @kick l4 [c r c r]8
end

sfx coin
1: @chime o6 l32 b >e8
end
```

Un instrument est une forme d'onde (`sine`, `triangle`, le `nestri` façon NES,
`saw`, `square`, `pulse25`, `pulse12`, `noise`, `pnoise`, et huit plus douces, `epiano`,
`organ`, `strings`, `reed`, `flute`, `brass`, `marimba` et `choir`, qui demandent v32lua
`20261219-dev` ou plus récent), un volume et une enveloppe : `adsr=1,8,0.6,8` monte en 1 trame, redescend en 8 jusqu'à 60 %, se maintient, et
s'éteint en 8 trames quand la note se termine. `vibrato`, `slide` (la grosse caisse est une
sinusoïde qui glisse vers le bas) et `pitch` (chaque note de charleston est un `c8`) le façonnent.
Une ligne de canal est du MML : `c d e f g a b` sont des notes, `8` une croche, `>` `<` une
octave au-dessus et en dessous, `l8` la durée par défaut, `[ ... ]2` une répétition, `|` sert
seulement à la lisibilité. Le format complet est décrit dans `doc/V32SYNTH.md` de v32lua ;
`v32tone check tune.tone` vérifie un fichier et `v32tone render tune.tone
theme theme.wav` le joue sans cartouche.

### --#tone et synth.*

```lua
--#tone tunes "tune.tone"

function init()
    synth.play(tunes.theme)                 -- le morceau, sur les voix de musique
end

function game_loop()
    if btnp(6) then synth.sfx(tunes.coin) end   -- un effet, par-dessus la musique
    if btnp(7) then synth.sfx(tunes.jump) end
    -- ... dessin ...
end
```

L'indication lit le fichier (une erreur nomme le fichier et la ligne), écrit les
formes d'onde en fichiers `.vsnd` à côté du XML et les y liste (pas d'étape
`wav2vircon`), et donne un nom à chaque morceau, effet et instrument :
`tunes.theme`, `tunes.coin`, `tunes.lead`. Ce sont des nombres que le compilateur
remplit ; il n'y a pas de table `tunes` à l'exécution. Le lecteur avance de
lui-même à la fin de chaque `game_loop()` (ou à chaque `system.wait()`), donc
il n'y a pas d'appel de mise à jour à oublier. Le reste de l'API est
`synth.stop([cue])`, `synth.playing([cue])`, `synth.volume(0..15)` et
`synth.note(voice, tunes.lead, note [, frames [, vol]])` pour jouer une note depuis le
code. `synth.volume(level, "music")` et `synth.volume(level, "sfx")` baissent la chanson ou les
effets seuls, et `synth.voicevolume(voice, level)` une seule voix (il faut v32lua `20261221-dev`
ou plus récent).

Le synthétiseur possède les **canaux 4 à 15**. Avec `--#tone` dans le programme,
`music.play` utilise toujours par défaut le canal 0 et `sfx.play()` sans canal
tourne seulement sur les canaux **1 à 3**, donc les deux ne se croisent jamais ; un canal que vous
nommez vous-même devrait être l'un des canaux 0 à 3.

### Le même air, enregistré

L'enregistrement vient du même fichier. `MEDIAtoVIRCON`, qui convertit
images et WAV pour la cartouche, joue aussi les fichiers `.tone`, et sa sortie
est l'audio même du synthétiseur, échantillon pour échantillon :

```sh
$ MEDIAtoVIRCON -o obj/tune.wav tune.tone          # le premier morceau, un passage : 13,72 s
$ MEDIAtoVIRCON -o tune.vsnd tune.tone             # ou directement en VSND
$ MEDIAtoVIRCON --song theme --loops 2 -o long.wav tune.tone
```

`synth.lua` le charge avec `--#sound TUNE "obj/tune.wav"` et le joue avec
`music.play(TUNE, 0, true)` : un passage d'un morceau en boucle se raccorde proprement à son
propre début. Le `Makefile` du dossier produit `obj/tune.wav` puis compile comme
d'habitude (`make` ; sans `MEDIAtoVIRCON`, `make MEDIA_WAV='v32tone render
tune.tone theme obj/tune.wav'`).

### Ce que coûte chacun

Mesuré avec cet exemple : la cartouche compilée avec seulement l'un des deux,
et le temps CPU par trame dans `v32sim` (`--frame-stats`), par rapport au même
programme sans aucun synthétiseur :

| | V32SYNTH | enregistré |
|---|---|---|
| le morceau | notes et lecteur : 7 352 octets de programme | 2 419 632 octets (13,72 s) |
| les formes d'onde | 21 600 octets (dont 16 400 pour `noise`) | aucune |
| la cartouche | 48 136 octets | 2 438 816 octets |
| CPU par trame | environ 660 cycles (0,26 % de 250 000) | aucun : le SPU le joue |
| changer le tempo, les instruments | modifier le `.tone` | le réenregistrer |
| le son possible | chiptune : dix-sept formes d'onde | n'importe lequel |

L'air synthétisé est environ **50 fois plus petit**, et un morceau plus long n'ajoute que
ses notes. Son prix : quelques centaines de cycles par trame, et le son lui-même :
ondes carrées et bruit. Les deux peuvent cohabiter dans un même jeu : le synthétiseur pour la musique et
les effets, des enregistrements pour une voix ou un jingle, sur les canaux 0 à 3.

### MIDI

La musique écrite dans un séquenceur peut arriver sous forme de fichier MIDI standard :

```sh
$ MEDIAtoVIRCON song.mid                           # song.tone (morceau « main »), à côté de song.mid
$ MEDIAtoVIRCON --grid 32 --voices 6 song.mid      # grille plus fine, au plus 6 canaux
```

Les notes sont arrondies à la grille, les accords répartis sur plusieurs canaux, et chaque note
reçoit un instrument de départ d'après son programme General MIDI (le canal de batterie
devient grosse caisse, caisse claire, charleston et tom). Retouchez le `.tone` à votre goût et
incluez-le avec `--#tone`. `v32tone midi song.mid` fait la même chose.

## Assembler le tout

[`examples/ch09-sound/`](examples/ch09-sound/) est un petit test sonore avec
de l'audio généré :

* [`make_assets.py`](examples/ch09-sound/make_assets.py), avec la seule bibliothèque
  standard, écrit trois WAV stéréo 16 bits à 44,1 kHz dans `assets/` (les
  fichiers générés sont versionnés) : `beep.wav` (0,12 s), `coin.wav` (0,25 s)
  et `loop.wav`, un arpège de quatre notes d'une seconde conçu pour boucler sans
  clic.
* [`soundtest.lua`](examples/ch09-sound/soundtest.lua) les enregistre avec
  `--#sound`, lance `loop.wav` comme musique en boucle sur le canal 0 dans `init()`,
  et réagit à la manette :

| Bouton | Rôle |
|---|---|
| A | `sfx.play(BEEP)` |
| B | `sfx.play(COIN, nil, 1.0, 1.5)` : la pièce une quinte plus haut |
| X | `sfx.play(BEEP, nil, 1.0, 0.5)` : le bip une octave plus bas |
| Start | Met en pause ou reprend la musique (bascule d'après `music.playing(0)`) |
| Y | Arrête et relance la musique |
| Haut / Bas | Volume de la musique (`music.volume(v, 0)`) |
| L / R | Vitesse de la musique, via `ioports.spu.chanspeed` |

À l'écran, il affiche le volume et la vitesse, si le canal 0 est
`PLAYING`/`PAUSED`/`STOPPED` (lu dans `ioports.spu.state`), une barre de
position pour la musique (`ioports.spu.chanpos` rapporté à `ioports.spu.length`), et une
rangée de 16 carrés, un par canal, verts en lecture et jaunes en
pause. Appuyez plusieurs fois sur A et regardez les effets parcourir les canaux 1 à
15 pendant que le canal 0 garde la musique.

Compilez comme d'habitude (chapitre 4), ou compilez simplement pour vérifier :

```sh
cd examples/ch09-sound
v32lua --no-build-scripts -o obj/soundtest.asm soundtest.lua
wav2vircon assets/beep.wav -o obj/beep.vsnd      # et coin, loop
```

<details>
<summary>Listing : soundtest.lua</summary>

```lua
--#title "Sound test (chapter 9)"
--#version "1.0"
--#sound BEEP "assets/beep.wav"
--#sound COIN "assets/coin.wav"
--#sound LOOP "assets/loop.wav"

local music_vol   = 0.6
local music_speed = 1.0

local function start_music()
    music.play(LOOP, 0, true, music_vol)        -- canal 0, en boucle
    ioports.spu.channel = 0
    ioports.spu.chanspeed = music_speed         -- music.play() n'a pas d'argument de vitesse
end

function init()
    ioports.gpu.bgcolor = 0xFF101830
    start_music()
end

function game_loop()
    ioports.gpu.clear()

    -- effets : sfx.play(sound [, channel [, volume [, speed]]])
    if btnp(5) then sfx.play(BEEP) end
    if btnp(6) then sfx.play(COIN, nil, 1.0, 1.5) end
    if btnp(7) then sfx.play(BEEP, nil, 1.0, 0.5) end

    -- commandes de lecture de la musique
    if btnp(4) then
        if music.playing(0) then music.pause(0) else music.resume(0) end
    end
    if btnp(8) then
        music.stop(0)
        start_music()
    end

    -- volume et vitesse, répétés pendant le maintien (compteurs de trames, chapitre 8)
    local changed = false
    if ioports.inp.up   > 0 and music_vol   < 2.0 then music_vol   = music_vol   + 0.02; changed = true end
    if ioports.inp.down > 0 and music_vol   > 0   then music_vol   = music_vol   - 0.02; changed = true end
    if ioports.inp.R    > 0 and music_speed < 2.0 then music_speed = music_speed + 0.01; changed = true end
    if ioports.inp.L    > 0 and music_speed > 0.5 then music_speed = music_speed - 0.01; changed = true end
    if changed then
        music.volume(music_vol, 0)
        ioports.spu.channel = 0
        ioports.spu.chanspeed = music_speed
    end

    -- état
    print(10, 10, "VOLUME")
    print(100, 10, music_vol)
    print(10, 30, "SPEED")
    print(100, 30, music_speed)

    ioports.spu.channel = 0
    local st = ioports.spu.state                -- 0x40 arrêté, 0x41 en pause, 0x42 en lecture
    if st == 0x42 then
        print(10, 50, "PLAYING")
    elseif st == 0x41 then
        print(10, 50, "PAUSED")
    else
        print(10, 50, "STOPPED")
    end

    -- barre de position de la musique (échantillons)
    ioports.spu.sound = LOOP
    local len = ioports.spu.length
    local pos = ioports.spu.chanpos
    rectfill(10, 90, 330, 100, rgba(50, 50, 70))
    rectfill(10, 90, 10 + 320 * pos / len, 100, rgba(90, 200, 255))

    -- carte des canaux : un carré par canal, allumé en lecture
    for ch = 0, 15 do
        ioports.spu.channel = ch
        local s = ioports.spu.state
        local x = 10 + ch * 24
        if s == 0x42 then
            rectfill(x, 130, x + 18, 148, rgba(90, 230, 130))
        elseif s == 0x41 then
            rectfill(x, 130, x + 18, 148, rgba(230, 200, 60))
        else
            rectfill(x, 130, x + 18, 148, rgba(60, 60, 80))
        end
    end
    print(10, 156, "CHANNELS 0..15")
end
```

</details>

Comportement attendu : un doux arpège de quatre notes boucle dès le début ; A, B et X
jouent de courts effets par-dessus ; Start le met en pause (l'état passe à
`PAUSED` et la barre de position se fige) puis le reprend ; Y le relance depuis
le début.

À essayer : donnez une introduction à `loop.wav` en fixant `loopstart` comme dans la
section sur les boucles ; remplacez `sfx.play(BEEP)` par `sfx.play(BEEP, 5)` et
regardez les effets atterrir l'un après l'autre sur le même canal ; changez `chanspeed` pour
voir la hauteur et le tempo varier ensemble.

---

← [8. Les entrées](08-input.fr.md) · [Index](README.fr.md) · [10. Tutoriel : Pong](10-tutorial-pong.fr.md) →
