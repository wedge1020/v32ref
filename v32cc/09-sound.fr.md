[English](09-sound.md) | [Español](09-sound.es.md) | **Français**

# 9. Le son

Vircon32 a une puce sonore, le **SPU**, qui fait un seul travail : il mixe jusqu'à seize **canaux**, chacun jouant un **son** de la cartouche, en un flux stéréo à 44 100 échantillons par seconde. Un programme ne produit jamais d'échantillons. Il choisit un son, règle le volume et la vitesse d'un canal, et dit *joue* ; le SPU fait le reste, trame après trame, sans autre aide. Ce chapitre explique ce modèle et les fonctions de `audio.h` qui le pilotent, puis construit dessus : des effets ponctuels avec une petite variation de hauteur, un canal pour chaque sorte d'effet afin qu'ils ne se coupent pas, une musique qui boucle et s'estompe entre les scènes, une **cartouche de test sonore**, et un petit **gestionnaire de son** en C qu'utilisent les jeux plus loin dans la série. Il se termine par ce que le son coûte en ROM et les erreurs que tout le monde fait une fois.

Il vous faut le [chapitre 4](04-the-build-pipeline.fr.md) (l'indication `#sound` et la compilation) et le [chapitre 6](06-game-loop-and-timing.fr.md) (la trame). Les entrées utilisent ici le `Pad` du [chapitre 8](08-input.fr.md). Le côté matériel se trouve dans la [référence de l'assembleur](../asmref.fr.md#spu). Les programmes se trouvent dans [`examples/ch09-sound/`](examples/ch09-sound/README.fr.md) ; compilez chacun avec `v32cc NAME.c -o obj/NAME.asm --rom-xml obj/NAME.xml && ./Make.sh`. Là où ce chapitre montre des lignes de **journal du SPU**, elles viennent de `v32orun --bios $V32_BIOS --cart bin/NAME.v32 -f 400 -s`, qui affiche chaque écriture d'un programme dans les ports du SPU (le [chapitre 17](17-debugging.fr.md) traite des exécuteurs).

## Sommaire

- [Le modèle du SPU](#le-modèle-du-spu)
  - [Sons, canaux et ceux qui sont sélectionnés](#sons-canaux-et-ceux-qui-sont-sélectionnés)
  - [Ce qui appartient au son et ce qui appartient au canal](#ce-qui-appartient-au-son-et-ce-qui-appartient-au-canal)
  - [Le son se produit à la frontière de trame](#le-son-se-produit-à-la-frontière-de-trame)
- [Mettre des sons dans la cartouche](#mettre-des-sons-dans-la-cartouche)
  - [Les fichiers WAV](#les-fichiers-wav)
  - [Mono, stéréo et fréquences](#mono-stéréo-et-fréquences)
- [Jouer un son](#jouer-un-son)
  - [play_sound et le canal qu'elle choisit](#play_sound-et-le-canal-quelle-choisit)
  - [Quand il n'y a pas de canal libre](#quand-il-ny-a-pas-de-canal-libre)
  - [play_sound_in_channel](#play_sound_in_channel)
  - [Un canal garde ce que vous lui avez donné](#un-canal-garde-ce-que-vous-lui-avez-donné)
- [Les paramètres](#les-paramètres)
  - [Le volume](#le-volume)
  - [La vitesse, c'est la hauteur](#la-vitesse-cest-la-hauteur)
  - [Boucle et points de boucle](#boucle-et-points-de-boucle)
  - [La position](#la-position)
- [Arrêter, mettre en pause et reprendre](#arrêter-mettre-en-pause-et-reprendre)
- [Interroger un canal : get_channel_state](#interroger-un-canal--get_channel_state)
- [Une cartouche de test sonore](#une-cartouche-de-test-sonore)
- [Les effets](#les-effets)
  - [Effets ponctuels](#effets-ponctuels)
  - [Variation de hauteur](#variation-de-hauteur)
  - [Un canal pour chaque sorte d'effet](#un-canal-pour-chaque-sorte-deffet)
- [La musique](#la-musique)
  - [Faire boucler un morceau](#faire-boucler-un-morceau)
  - [Changements de scène et fondus](#changements-de-scène-et-fondus)
- [Un gestionnaire de son](#un-gestionnaire-de-son)
- [Ce que coûte le son : la ROM](#ce-que-coûte-le-son--la-rom)
- [De la musique avec V32SYNTH](#de-la-musique-avec-v32synth)
  - [Le fichier .tone](#le-fichier-tone)
  - [#tone et le lecteur](#tone-et-le-lecteur)
  - [Le même air, enregistré](#le-même-air-enregistré)
  - [Ce que coûte chacun](#ce-que-coûte-chacun)
  - [MIDI](#midi)
- [Erreurs courantes](#erreurs-courantes)
- [Résumé](#résumé)

## Le modèle du SPU

```mermaid
flowchart LR
    subgraph cart [Cartouche]
        s0["son 0"]
        s1["son 1"]
        s2["son 2 ..."]
    end
    bios["son -1 du BIOS<br/>(le jingle de démarrage)"]
    subgraph spu [SPU]
        c0["canal 0"]
        c1["canal 1"]
        c15["canal 15"]
    end
    cart --> spu
    bios --> spu
    c0 --> mix(("mixage"))
    c1 --> mix
    c15 --> mix
    mix --> gv["x volume global"] --> out(["stéréo, 44 100 Hz"])
```

### Sons, canaux et ceux qui sont sélectionnés

Un **son** est une ressource de la cartouche : une suite d'échantillons stéréo de 16 bits à 44 100 Hz, numérotés 0, 1, 2 dans l'ordre des indications `#sound` ([chapitre 4](04-the-build-pipeline.fr.md)). Une cartouche peut en transporter jusqu'à 1024. Il existe aussi un son qui n'est pas à vous : **le son -1 est le son propre du BIOS**, le jingle du logo de démarrage, que le BIOS joue sur le canal 0 (la première ligne de chaque journal du SPU ci-dessous est le BIOS qui le lance, à la trame 30).

Un **canal** est un lecteur : on lui assigne un son, il a un volume et une vitesse, ainsi qu'un état (arrêté, en pause, en lecture) et une position dans son son. Il y en a **16**, numérotés de 0 à 15 (`sound_channels` dans `audio.h`), et un son qui joue sur un canal n'affecte pas les autres, donc jusqu'à seize sons peuvent retentir à la fois.

Les ports de configuration du SPU agissent sur un son *sélectionné* ou un canal *sélectionné*, comme ceux du GPU agissent sur la texture et la région sélectionnées. `select_sound( n )` choisit le son que modifient les fonctions `set_sound_*` ; `select_channel( c )` choisit le canal que modifient les fonctions `set_channel_*`, ainsi que les commandes de lecture et d'arrêt. Presque toutes les fonctions de `audio.h` sélectionnent pour vous ; les exceptions sont les mutateurs, qui utilisent ce qui est sélectionné.

### Ce qui appartient au son et ce qui appartient au canal

C'est la partie du modèle qui surprend :

| Propriété | Appartient | Réglée avec | Par défaut |
|---|---|---|---|
| boucle activée ou non *au début de la lecture* | au **son** | `set_sound_loop` | désactivée |
| début de boucle, fin de boucle (en échantillons) | au **son** | `set_sound_loop_start`, `set_sound_loop_end` | 0 et le dernier échantillon |
| volume | au **canal** | `set_channel_volume` | **0.5** (plage de 0.0 à 8.0) |
| vitesse | au **canal** | `set_channel_speed` | 1.0 (plage de 0.0 à 128.0) |
| position | au **canal** | `set_channel_position` | 0 |
| boucle activée ou non *maintenant* | au **canal** | `set_channel_loop` | copiée du son à la lecture |
| le volume principal | au **SPU** | `set_global_volume` | 1.0 (plage de 0.0 à 2.0) |

Ce que vous entendez, c'est `global volume x channel volume x the samples`. Un nouveau canal est à **mi-volume** (0.5), pas au maximum, et un effet que vous réglez à 1.0 est deux fois plus fort qu'un effet laissé tel quel. Les valeurs hors plage sont bornées, et les absurdités (un numéro de canal de 40) sont ignorées sans erreur, comme partout dans le SPU ([mauvaises valeurs](../asmref.fr.md#spu)).

### Le son se produit à la frontière de trame

Le SPU produit l'équivalent d'une trame d'audio, 735 échantillons, **quand la trame commence**, et fait avancer d'autant chaque canal en lecture. Ce que fait le programme pendant une trame s'entend à partir de la trame suivante, en un seul lot, dans l'ordre où cela a été émis. Deux conséquences : une commande prend effet avec au plus une trame (16,7 ms) de retard, ce que personne n'entend, et deux commandes dans la même trame sont appliquées ensemble, ce qui explique que « arrêter, puis jouer » dans une même trame soit un redémarrage.

## Mettre des sons dans la cartouche

### Les fichiers WAV

L'indication de cartouche est `#sound NAME "path.wav"` ([chapitre 4](04-the-build-pipeline.fr.md#les-quatre-indications-de-cartouche)) : elle donne à `NAME` le numéro du son et met le fichier dans le XML, et la compilation générée le convertit avec le `wav2vircon` officiel en `.vsnd` (MP3, Ogg, FLAC et les autres formats passent par le convertisseur communautaire [MEDIAtoVIRCON](04-the-build-pipeline.fr.md#autres-formats-de-médias--mediatovircon)). Mettez les indications dans un seul en-tête que chaque programme inclut. [`sounds.h`](examples/ch09-sound/sounds.h) :

```c
#sound SND_BEEP      "assets/beep.wav"
#sound SND_EXPLOSION "assets/explosion.wav"
#sound SND_JUMP      "assets/jump.wav"
#sound SND_MUSIC     "assets/music.wav"

#define SOUND_COUNT 4
```

Les quatre fichiers WAV sont écrits par [`make_assets.py`](examples/ch09-sound/make_assets.py) (Python avec `numpy` et le module standard `wave`), si bien que vous pouvez voir exactement comment chacun est fabriqué, et le modifier :

```text
$ python3 make_assets.py
wrote assets/beep.wav: 6615 samples, 1 channel(s)
wrote assets/explosion.wav: 30869 samples, 1 channel(s)
wrote assets/jump.wav: 11025 samples, 1 channel(s)
wrote assets/music.wav: 158760 samples, 2 channel(s)

music.wav: intro = 17640 samples, body = 141120 samples, total = 158760
loop start = 17640, loop end = 158759 (the last sample)
```

| Fichier | Comment il est fabriqué | Durée |
|---|---|---|
| `beep.wav` | une sinusoïde à 880 Hz avec un fondu de sortie | 0,15 s |
| `explosion.wav` | un bruit blanc à travers un filtre passe-bas dont la fréquence de coupure descend, avec une décroissance rapide | 0,70 s |
| `jump.wav` | une sinusoïde qui balaie de 300 à 900 Hz, avec un peu de troisième harmonique | 0,25 s |
| `music.wav` | un arpège d'un temps (l'intro) puis un corps de huit notes avec la basse à gauche et la mélodie à droite ; chaque note s'éteint jusqu'à zéro avant la suivante | 3,6 s |

### Mono, stéréo et fréquences

La série utilise l'interface officielle de `wav2vircon` : `wav2vircon in.wav -o out.vsnd`, avec `-r RATE` pour la fréquence de sortie (1000 à 100000 Hz ; **la valeur par défaut est 44100, la fréquence propre de la console**, et `-r 0` garde la fréquence d'entrée) et `-v` pour les détails. Il lit les fichiers WAV via SDL, et l'entrée sûre est du PCM simple, 16 bits.

- **Mono ou stéréo : cela n'a pas d'importance pour la cartouche.** Un `.vsnd` est *toujours* en stéréo 16 bits ; `wav2vircon` transforme un fichier mono en stéréo en donnant le même signal aux deux oreilles. Un fichier mono fait la moitié de la taille sur disque et dans le WAV, et exactement la même dans la ROM. N'utilisez la stéréo que lorsque les deux côtés diffèrent, comme pour la musique ici.
- **Gardez la source à 44 100 Hz.** Le SPU prend 44 100 échantillons par seconde quel que soit le fichier. Un son converti à une autre fréquence et gardé à cette fréquence (`-r 0`) jouerait à la mauvaise vitesse, donc laissez l'outil rééchantillonner à 44 100 et, si vous avez besoin d'un son plus grave ou plus aigu, changez plutôt la **vitesse du canal**.
- **Chaque échantillon coûte 4 octets dans la cartouche**, la taille d'une trame stéréo de 16 bits. [Plus bas](#ce-que-coûte-le-son--la-rom) figurent les tailles réelles.

## Jouer un son

### play_sound et le canal qu'elle choisit

`int play_sound( int sound_id )` est la fonction que veulent la plupart des programmes. Elle parcourt les canaux à partir de 0 à la recherche d'un canal dont l'état est *arrêté*, lui assigne le son, le lance, et **renvoie le numéro du canal** choisi. [`beep.c`](examples/ch09-sound/beep.c) est tout le programme :

```c
int last_channel = -2;       // -2 : rien n'a encore été joué

int main( void )
{
    while( 1 )
    {
        select_gamepad( 0 );

        // une valeur de 1 est la première trame d'un appui : un bip par appui, quelle que soit la durée du maintien de A
        if( gamepad_button_a() == 1 )
            last_channel = play_sound( SND_BEEP );

        // ... dessiner le compte et last_channel ...
        end_frame();
    }
}
```

Le journal d'un appui sur A :

```text
F30 SPU SelectedChannel = 0 (0x0)
F30 SPU ChannelAssignedSound = -1 (0xFFFFFFFF)
F30 SPU Command = 48 (0x30)
F301 SPU SelectedChannel = 0 (0x0)
F301 SPU ChannelAssignedSound = 0 (0x0)
F301 SPU Command = 48 (0x30)
```

Les trois premières lignes sont le BIOS : canal 0, son -1, commande `0x30` (`SPUCommand_PlaySelectedChannel`, [commandes](../asmref.fr.md#commandes-du-spu)). Les trois dernières sont `play_sound` : elle a sélectionné le canal 0 (libre, parce que le son du logo s'est terminé depuis longtemps), assigné le son 0, et lancé la lecture. Ces trois écritures sont *tout* ce que représente jouer un son. Le volume et la vitesse du canal n'ont pas été écrits, donc le son a joué avec les valeurs par défaut.

Comme `play_sound` prend le premier canal arrêté, le numéro qu'elle renvoie dépend de ce qui joue par ailleurs. Deux explosions à trois trames d'intervalle (chacune dure 42 trames) utilisent les canaux 0 et 1 :

```text
F301 SPU SelectedChannel = 0 (0x0)
F301 SPU ChannelAssignedSound = 1 (0x1)
F301 SPU Command = 48 (0x30)
F304 SPU SelectedChannel = 1 (0x1)
F304 SPU ChannelAssignedSound = 1 (0x1)
F304 SPU Command = 48 (0x30)
```

(C'est `channels.c`, qui joue l'explosion deux fois.) Le programme apprend quel canal il a obtenu grâce à la valeur de retour, et peut la garder pour arrêter ou modifier ce son plus tard.

### Quand il n'y a pas de canal libre

Si les seize canaux sont occupés, `play_sound` **ne joue rien et renvoie -1**. Il n'y a ni erreur ni son. [`channels.c`](examples/ch09-sound/channels.c) le rend visible : tapez A dix-huit fois, à deux trames d'intervalle, avec l'explosion de 42 trames :

![L'écran de channels.c : 18 appuis, le dernier play_sound a renvoyé -1, 2 refusés, les 16 canaux en lecture](images/ch09-channels-full.png)

Les seize premiers appuis ont pris les canaux 0 à 15, et les deux derniers n'en ont trouvé aucun. Un jeu qui joue un son qu'il ne peut pas se permettre de perdre (le jingle de game over) ne doit pas le laisser au hasard : voir [un canal pour chaque sorte d'effet](#un-canal-pour-chaque-sorte-deffet).

> [!NOTE]
> `play_sound` trouve un canal en regardant l'état *arrêté*. Un canal **en pause** n'est pas libre, et un son **en boucle** ne s'arrête jamais de lui-même, donc un son en boucle lancé avec `play_sound` occupe un canal (le premier trouvé) jusqu'à ce que vous l'arrêtiez. Pour la musique, utilisez un canal à vous.

### play_sound_in_channel

`void play_sound_in_channel( int sound_id, int channel_id )` est la même chose sans la recherche : vous dites quel canal. Elle sélectionne le canal, assigne le son et lance la lecture. Elle ne renvoie rien, et elle a un piège qui mérite son propre avertissement.

> [!WARNING]
> **Le son d'un canal ne peut être changé que lorsque le canal est arrêté.** Si le canal est en lecture (ou en pause), l'assignation est ignorée en silence, et la commande de lecture **relance l'ancien son** depuis le début. `play_sound_in_channel( SND_JUMP, 3 )` sur un canal qui joue l'explosion relance l'*explosion*.

Le journal montre les deux moitiés du problème. Ce programme joue l'explosion sur le canal 3 à la trame 5 et le saut sur le même canal à la trame 10, alors que l'explosion retentit encore. En relisant l'état du canal à chaque trame :

| trame | ce qu'a fait le programme | état | son assigné | position |
|---|---|---|---|---|
| 5 | `play_sound_in_channel( SND_EXPLOSION, 3 )` | arrêté | -1 | 0 |
| 6 à 9 | | en lecture | 1 (explosion) | 735, 1470, ... |
| 10 | `play_sound_in_channel( SND_JUMP, 3 )` | en lecture | 1 | 3675 |
| 11 | | en lecture | **1, toujours l'explosion** | **735 : relancé** |

La correction consiste à arrêter d'abord le canal (`stop_channel( c )`, puis `play_sound_in_channel`), ce qui prend effet dans la trame dans l'ordre des commandes, ou à donner à chaque son son propre canal. Le gestionnaire de son [plus bas](#un-gestionnaire-de-son) fait la première chose, et la table des effets la seconde.

### Un canal garde ce que vous lui avez donné

Le volume, la vitesse et le son assigné **appartiennent au canal et restent** après la fin du son et après un arrêt. Arrêter rembobine la position à 0, et rien d'autre. Un programme qui a réglé le canal 3 à un volume de 2.0 et une vitesse de 1.5 pour un saut trouvera le son suivant sur le canal 3 au volume 2.0 et à la vitesse 1.5. En relisant le canal après un arrêt et une nouvelle lecture, dans la même exécution que ci-dessus :

| trame | ce qu'a fait le programme | volume | vitesse | état | position |
|---|---|---|---|---|---|
| 20 | | 0.5 | 1.0 | en lecture | 7350 |
| 20 | `set_channel_volume( 2.0 )`, `set_channel_speed( 1.5 )` | | | | |
| 21 | | 2.0 | 1.5 | en lecture | 8452 (735 x 1.5 de plus) |
| 30 | `stop_channel( 3 )` | 2.0 | 1.5 | en lecture | 18375 |
| 31 | | 2.0 | 1.5 | arrêté | 0 |
| 32 | `play_sound_in_channel( SND_JUMP, 3 )` | 2.0 | 1.5 | arrêté | 0 |
| 33 | | 2.0 | 1.5 | **en lecture** | 1102 |

Réglez donc le volume et la vitesse **à chaque lecture**, sauf si le canal n'a jamais servi qu'à une seule chose.

## Les paramètres

### Le volume

`set_channel_volume( float )` règle le volume d'un canal, de 0.0 (silencieux) à 8.0 (huit fois le niveau du fichier, ce qui sature pour tout fichier enregistré fort). La valeur par défaut est 0.5. `set_global_volume( float )` met à l'échelle *tout*, de 0.0 à 2.0, et sert à un écran d'options ; `get_global_volume()` le lit. Le volume d'un canal peut être changé pendant la lecture, et c'est ainsi que fonctionne un fondu ([voir plus bas](#changements-de-scène-et-fondus)).

> [!TIP]
> Choisissez les niveaux de vos effets une fois pour toutes, dans une table, avec le plus fort à environ 1.0, et laissez le volume global à 1.0. Équilibrer à l'oreille, un `set_channel_volume` enfoui dans une fonction à la fois, c'est ainsi qu'un jeu finit avec un bip plus fort que son explosion.

### La vitesse, c'est la hauteur

`set_channel_speed( float )` indique combien d'échantillons du son le canal consomme par échantillon de sortie. **1.0 est le fichier tel qu'il a été enregistré, 2.0 le joue deux fois plus vite et une octave plus haut (et deux fois moins longtemps), 0.5 une octave plus bas et deux fois plus longtemps.** C'est une commande de vitesse de bande : la hauteur et la durée bougent ensemble. La plage va de 0.0 à 128.0. Dans le [test sonore](#une-cartouche-de-test-sonore), vous pouvez l'entendre : réglez la vitesse avec GAUCHE et DROITE et appuyez sur A.

La position du canal avance de `735 x speed` échantillons par trame ; à 1.5, cela donne les 1102 vus plus haut. `get_channel_speed( c )` la relit.

### Boucle et points de boucle

La boucle est l'endroit où la séparation entre son et canal compte. La boucle se règle **sur le son**, avant la lecture :

```c
select_sound( SND_MUSIC );
set_sound_loop( true );               // jouer en boucle...
set_sound_loop_start( 17640 );        // ...en revenant à cet échantillon (par défaut 0)
// set_sound_loop_end( n );           // ...depuis celui-ci (par défaut : le dernier échantillon)
play_sound_in_channel( SND_MUSIC, CH_MUSIC );
```

et `Play` **copie le drapeau de boucle du son dans le canal** (en écrasant celui du canal). C'est pourquoi oublier `set_sound_loop` donne un son qui ne joue qu'une fois, et pourquoi le régler *après* le début du son ne change rien pour cette lecture. Le drapeau propre au canal, `set_channel_loop( bool )`, peut être changé pendant la lecture : `set_channel_loop( false )` sur un canal en boucle le fait jouer jusqu'à la fin puis s'arrêter, une façon douce de terminer une boucle.

Les points de boucle sont des **numéros d'échantillon** comptés depuis le début du son, tous deux inclus, le début avant la fin (une boucle exige `loop_end > loop_start`). L'intérêt d'un début autre que 0 est une intro qui joue une fois et un corps qui se répète : `music.wav` a 17 640 échantillons (0,4 s) d'arpège, puis son corps de 3,2 s. En lisant la position du canal, trame par trame, au moment où la musique atteint la fin de son son :

```text
frame   232    233    234    235
pos  158025  17641  18376  19111
```

La position est passée de la fin du son au début de la boucle, et non à 0 : l'intro ne s'entend plus. Ce que vous entendez à la jointure, c'est le dernier échantillon du corps suivi du premier du corps, donc une boucle ne sonne proprement que si le son lui-même est fait pour se raccorder : `make_assets.py` termine chaque note du corps à zéro, et un enregistrement de musique demande le même soin à la coupure.

### La position

`set_channel_position( n )` et `get_channel_position( c )` déplacent et lisent l'endroit où se trouve un canal, en échantillons (un entier, même quand la vitesse est fractionnaire). Les positions servent à des effets comme « lancer le son du moteur au bon endroit » ou à une barre de progression. Un canal arrêté est à 0.

## Arrêter, mettre en pause et reprendre

| Fonction | Ce qu'elle fait |
|---|---|
| `stop_channel( c )` | le canal est arrêté ; la position revient à 0 |
| `pause_channel( c )` | le canal est mis en pause là où il est (aucun effet sur un canal arrêté) |
| `play_channel( c )` | joue le son assigné au canal ; **reprend** un canal en pause ; relance un canal en lecture |
| `stop_all_channels()` | arrête tous les canaux |
| `pause_all_channels()` | met en pause tous les canaux (ceux qui jouent) |
| `resume_all_channels()` | reprend tous les canaux en pause |

Les états réels, issus de l'exécution qui a mis en pause le canal 5 à la trame 150, l'a repris à 160, et a mis en pause puis repris tous les canaux à 170 et 175 (la musique, qui joue tout le temps) :

```text
frame      150    151    160    161    170    171    175    176
state     0x42   0x41   0x41   0x42   0x42   0x41   0x41   0x42
position 108780 108780 108780 109515 116130 116130 116130 116865
```

La position reste immobile pendant la pause et repart du même endroit. Mettre le jeu en pause, c'est donc `pause_all_channels()` en entrant dans l'écran de pause et `resume_all_channels()` en en sortant. Un game over ou un changement de scène appelle `stop_all_channels()` (le `sfx_init` du gestionnaire le fait au début).

## Interroger un canal : get_channel_state

`int get_channel_state( int channel_id )` renvoie l'une de trois valeurs, définies dans `audio.h` :

| Constante | Valeur | Signification |
|---|---|---|
| `channel_stopped` | `0x40` | ne joue pas : libre, ou son son est terminé |
| `channel_paused` | `0x41` | en pause, reprendra là où il était |
| `channel_playing` | `0x42` | en lecture |

Un son sans boucle qui atteint sa fin laisse le canal *arrêté* de lui-même, donc « mon explosion retentit-elle encore ? » s'écrit `get_channel_state( CH_WORLD ) == channel_playing`. Un son en boucle ne le fait jamais.

> [!IMPORTANT]
> `get_channel_state`, `get_channel_speed` et `get_channel_position` **sélectionnent le canal sur lequel on les interroge**, comme effet de bord (regardez leur source dans `audio.h`). Si vous lisez l'état du canal 7 puis appelez `set_channel_volume( 0.8 )` en pensant au canal 2, c'est le canal 7 qui change. Faites toujours `select_channel( c )` juste avant les mutateurs, comme le fait `sfx.h`, et ne comptez jamais sur le fait que la sélection a survécu à un appel.

## Une cartouche de test sonore

Un test sonore est le premier programme à écrire pour n'importe quel jeu : il rend chaque son audible sans jouer au jeu, avec exactement le volume et la hauteur qu'utilisera le jeu. [`soundtest.c`](examples/ch09-sound/soundtest.c) vous laisse choisir un son, le façonner, le jouer et observer les seize canaux :

| Commande | Effet |
|---|---|
| HAUT / BAS | choisir le son |
| GAUCHE / DROITE | vitesse moins / plus 0.1 (avec répétition automatique) |
| L / R | volume moins / plus 0.1 |
| A | le jouer, sur le premier canal libre, avec cette vitesse et ce volume |
| B | arrêter tous les canaux |
| X | tout mettre en pause, ou tout reprendre |
| Y | activer ou désactiver le drapeau de boucle du son choisi |
| START | revenir à la vitesse 1.0 et au volume 0.5 |

La manette est lue une fois dans le `Pad` du [chapitre 8](08-input.fr.md#une-structure-dentrées-lue-une-fois-par-trame) (`pad_pressed` pour les commandes à coup unique, `pad_repeat` pour les touches qu'on veut maintenir). Jouer, ce sont les trois étapes que demande le modèle. Le programme cherche lui-même un canal libre (c'est ce que fait `play_sound`), **afin que le volume et la vitesse puissent être réglés sur ce canal avant que le son ne commence** :

```c
// le premier canal dont l'état est arrêté, ou -1
int free_channel( void )
{
    for( int c = 0; c < sound_channels; c++ )
        if( get_channel_state( c ) == channel_stopped )
            return c;
    return -1;
}

...
    if( pad_pressed( &pad, PAD_A ) )
    {
        int c = free_channel();
        if( c >= 0 )
        {
            // le volume et la vitesse d'abord (ils appartiennent au canal), puis assigner et jouer
            select_channel( c );
            set_channel_volume( volume );
            set_channel_speed( speed );
            play_sound_in_channel( picked, c );
        }
    }
```

La boucle principale configure une fois la boucle de la musique (`select_sound( SND_MUSIC )`, début de boucle à 17 640, boucle activée), et l'écran relit tout depuis le SPU : la durée du son choisi (le port `SPU_SoundLength`, pour lequel `audio.h` n'a pas de fonction, donc `sfx.h` en a une de deux lignes), la vitesse et le volume qu'utilisera le prochain A, et pour chaque canal son état, son son assigné et sa position.

Ici, l'explosion a été lancée à la vitesse 1.2, puis la musique (son 3) et une deuxième explosion à la vitesse 1.0, à quelques trames d'intervalle :

![Le test sonore avec la musique sur le canal 0 et une explosion sur le canal 1, toutes deux en lecture, avec leurs positions](images/ch09-soundtest-playing.png)

et dix trames plus tard, après X (les deux mêmes canaux, `=` pour en pause, positions figées) :

![Le test sonore avec les deux canaux en pause](images/ch09-soundtest-paused.png)

Le même écran montre l'état « arrêté » par un point, et le canal pris par un son qui boucle (la musique) reste `>` jusqu'à ce que vous appuyiez sur B.

## Les effets

### Effets ponctuels

Un effet (un saut, une pièce, un tir) est un son court qui joue une fois quand quelque chose se produit. Le motif est : **détecter l'événement, et jouer le son à cette trame**. C'est l'événement, et non l'état, qui déclenche : « le joueur a *appuyé* sur saut » (`== 1`, [chapitre 8](08-input.fr.md#maintenu-enfoncé-relâché)) ou « la balle a *touché* la raquette », et non « le bouton est enfoncé » ou « la balle est en contact avec la raquette ». Un son lancé à chaque trame est le bogue le plus courant en la matière : voir [les erreurs](#erreurs-courantes) et `held.c`.

### Variation de hauteur

Entendre le même échantillon trente fois en une minute est lassant, et c'est la chose la moins chère à corriger : **jouez-le à une vitesse légèrement différente à chaque fois**. Un écart de 5 à 15 pour cent suffit à rendre une explosion ou un bruit de pas vivant sans en faire un son différent. Les nombres aléatoires sont le `rand()` du [chapitre 6](06-game-loop-and-timing.fr.md#les-nombres-aléatoires), transformé en flottant de -1.0 à 1.0 :

```c
// un nombre aléatoire de -1.0 à 1.0
float random_signed( void )
{
    return ( rand() % 2001 - 1000 ) / 1000.0;
}

    set_channel_speed( 1.0 + e->pitch_spread * random_signed() );
```

Avec un écart de 0.10, les vitesses tombent entre 0.90 et 1.10. La vitesse change la durée autant que la hauteur, donc une accélération de 10 pour cent raccourcit le son d'environ 9 pour cent, ce qui est sans conséquence pour un effet. (Un bip qui fait partie d'une interface utilisateur doit avoir un écart de 0 : un blip qui change de hauteur ressemble à une erreur.)

### Un canal pour chaque sorte d'effet

Si chaque effet passe par `play_sound`, ils partagent un réservoir de seize canaux et personne ne sait quel canal reçoit un son, ni s'il en reste un. La façon de rendre le son **prévisible** est de donner à chaque *sorte* de son un canal à lui, selon un plan que vous écrivez :

| Canal | Pour | Pourquoi |
|---|---|---|
| 0 | l'interface utilisateur (blips) | doit toujours s'entendre ; jamais interrompue par le jeu |
| 1 | le joueur (sauts, tirs) | un à la fois : un nouveau saut remplace le précédent |
| 2 | le monde (explosions) | forts et longs ; ne doivent pas couper un saut |
| 15 | la musique | toujours le dernier, pour que les effets puissent croître à partir de 0 |

Ce que cela apporte :

- **Les effets de sortes différentes ne se coupent jamais.** Une explosion sur le canal 2 ne peut pas interrompre un saut sur le canal 1, parce qu'elle n'est pas sur le canal 1.
- **Les effets d'une même sorte se remplacent, et c'est ce que vous voulez.** Deux sauts rapprochés ne doivent pas être deux voix qui se chevauchent ; un nouveau relance le canal. Un son qui doit se chevaucher (des explosions rapides) a besoin de deux canaux, ce qui signifie que la table reçoit un second canal pour lui et que le gestionnaire alterne ; la table de ce chapitre en garde un seul.
- **On ne peut pas en manquer.** Les effets utilisent une poignée fixe de canaux, donc le « pas de canal libre, pas de son » de `play_sound` ne peut pas arriver au jingle de game over, et la musique n'entre jamais en concurrence avec eux.
- **Vous pouvez mettre en pause et mixer par sorte.** Arrêter les sons du monde, c'est un seul `stop_channel`.

Le prix est un peu de planification, et le fait que vous devez **arrêter le canal avant d'y jouer un son différent**, comme [montré plus haut](#play_sound_in_channel). Le gestionnaire de son le fait pour vous.

## La musique

### Faire boucler un morceau

La musique est un son long avec son drapeau de boucle activé, joué sur un canal que rien d'autre n'utilise. `music.wav` dure 3,6 s et utilise des [points de boucle](#boucle-et-points-de-boucle) pour sauter son intro à la répétition. Le morceau d'un vrai jeu est plus long (30 à 90 secondes) et sa durée est son coût : c'est la plus grosse chose de la cartouche ([voir plus bas](#ce-que-coûte-le-son--la-rom)).

Lancer la musique, comme le montre le journal (`music_start` dans le gestionnaire, depuis `manager.c`, trame 301) :

```text
F301 SPU SelectedSound = 3 (0x3)
F301 SPU SoundPlayWithLoop = 1 (0x1)
F301 SPU SoundLoopStart = 17640 (0x44E8)
F301 SPU SelectedChannel = 15 (0xF)
F301 SPU Command = 50 (0x32)
F301 SPU SelectedChannel = 15 (0xF)
F301 SPU ChannelVolume = 0
F301 SPU ChannelSpeed = 1
F301 SPU SelectedChannel = 15 (0xF)
F301 SPU ChannelAssignedSound = 3 (0x3)
F301 SPU Command = 48 (0x30)
```

Dans l'ordre : la boucle du **son** est configurée (son sélectionné 3, boucle activée, début de boucle) ; le canal est **arrêté** (commande `0x32`, pour que l'assignation prenne) ; son volume est réglé à 0 et sa vitesse à 1 ; le son est assigné et joué (`0x30`). Le volume est à 0 parce que la musique arrive en fondu.

### Changements de scène et fondus

La musique appartient aux **scènes**, et le changement de scène ([la machine à états du chapitre 6](06-game-loop-and-timing.fr.md#une-machine-à-états-pour-le-titre-la-partie-et-le-game-over)) est le seul endroit qui la lance et l'arrête. Un démarrage ou un arrêt brusque fait un « pop » ; un fondu est une courte rampe du volume du canal, un pas par trame, il lui faut donc un peu d'état : où en est le volume, où il va, et à quelle vitesse. `music_update()` le fait avancer une fois par trame :

```c
// change le volume vers target sur le nombre de trames donné
void music_fade_to( float target, int frames )
{
    music_target = target;
    music_step = ( target - music_volume ) / frames;
}

// une fois par trame : fait avancer un fondu
void music_update( void )
{
    if( music_volume == music_target )
        return;

    music_volume += music_step;

    // arrivé (ou dépassé)
    if( ( music_step > 0.0 && music_volume >= music_target ) ||
        ( music_step < 0.0 && music_volume <= music_target ) )
    {
        music_volume = music_target;
        if( music_stop_at_zero && music_volume == 0.0 )
            music_stop();
    }

    select_channel( CH_MUSIC );
    set_channel_volume( music_volume );
}
```

`manager.c` fait entrer la musique en fondu sur 60 trames (une seconde) quand la scène de jeu commence, et la fait sortir en fondu sur 45 trames quand elle se termine, `music_fade_out` arrêtant le canal quand le volume atteint zéro. Le journal du SPU du fondu d'entrée est une écriture de `ChannelVolume` par trame :

```text
F301 SPU ChannelVolume = 0.01
F302 SPU ChannelVolume = 0.02
F303 SPU ChannelVolume = 0.03
...
F340 SPU ChannelVolume = 0.4
```

et la fin du fondu de sortie, qui atteint zéro (à l'arrondi d'un flottant près) puis arrête le canal :

```text
F444 SPU ChannelVolume = 0.0133337
F445 SPU ChannelVolume = 3.18512e-07
F446 SPU Command = 50 (0x32)
```

> [!NOTE]
> Un pas de `target - volume` divisé par le nombre de trames arrive à l'arrondi près de la cible, jamais exactement dessus ; c'est pourquoi `music_update` teste « atteint ou dépassé » plutôt qu'« égal », puis fixe exactement la cible.

Le même écran avec les effets qui se déclenchent par-dessus la musique :

![manager.c dans la scène de jeu : la musique en fondu d'entrée (47 pour cent), un saut à la vitesse 90 pour cent et une explosion à 89 pour cent, chacun sur son propre canal](images/ch09-manager.png)

Les vitesses, 90 et 89 pour cent, sont la variation de hauteur ; la musique est sur le canal 15, les effets sur 1 et 2.

## Un gestionnaire de son

Les éléments ci-dessus forment un petit module, [`sfx.h`](examples/ch09-sound/sfx.h), qu'incluent les jeux des chapitres [10](10-tutorial-pong.fr.md) à [12](12-tutorial-scroller.fr.md) afin que le code du jeu ne mentionne jamais un numéro de canal ni un volume. Son cœur est une **table d'effets** :

```c
// chaque sorte de son a son propre canal, pour que l'un ne coupe jamais l'autre
#define CH_UI         0       // blips des menus
#define CH_PLAYER     1       // sauts, tirs
#define CH_WORLD      2       // explosions
#define CH_MUSIC      15      // la musique, toujours le dernier canal

// les effets du jeu : l'indice dans la table ci-dessous
enum { FX_BLIP, FX_JUMP, FX_EXPLODE, FX_COUNT };

// un effet : quoi jouer et comment
typedef struct
{
    int   sound;           // SND_... de sounds.h
    int   channel;         // CH_... : où il joue
    float volume;          // volume du canal, 0.0 à 8.0 (la valeur par défaut du SPU est 0.5)
    float pitch_spread;    // la vitesse varie au plus de cette quantité dans un sens ou dans l'autre (0.0 = toujours la même)
} Effect;

const Effect effects[ FX_COUNT ] =
{
    [ FX_BLIP    ] = { SND_BEEP,      CH_UI,     0.6, 0.00 },
    [ FX_JUMP    ] = { SND_JUMP,      CH_PLAYER, 0.5, 0.10 },
    [ FX_EXPLODE ] = { SND_EXPLOSION, CH_WORLD,  1.0, 0.15 },
};
```

(Une table à initialiseurs désignés en ROM : [chapitre 5](05-c-on-vircon32.fr.md).) Une seule fonction joue n'importe lequel d'entre eux :

```c
// joue un effet sur son canal, en le relançant s'il joue déjà
void sfx_play( int effect )
{
    const Effect* e = &effects[ effect ];

    // arrêter d'abord : le son d'un canal ne peut être changé que lorsque le canal est arrêté,
    // et deux effets peuvent partager un canal
    stop_channel( e->channel );

    // le volume et la vitesse appartiennent au canal et restent réglés depuis la dernière fois, donc régler les deux à chaque fois
    set_channel_volume( e->volume * sfx_volume );
    set_channel_speed( 1.0 + e->pitch_spread * random_signed() );

    play_sound_in_channel( e->sound, e->channel );
}
```

Le jeu dit `sfx_play( FX_JUMP )` au moment de l'événement, et tout ce qui concerne *la façon* dont sonne un saut vit dans une ligne de la table : rééquilibrer un jeu, c'est modifier des nombres à cet endroit. Le journal du SPU d'un `sfx_play( FX_JUMP )` (trame 341 de `manager.c`) :

```text
F341 SPU SelectedChannel = 1 (0x1)
F341 SPU Command = 50 (0x32)
F341 SPU ChannelVolume = 0.5
F341 SPU ChannelSpeed = 0.9001
F341 SPU SelectedChannel = 1 (0x1)
F341 SPU ChannelAssignedSound = 2 (0x2)
F341 SPU Command = 48 (0x30)
```

Arrêt ; volume 0.5 ; vitesse 0.9001 (la hauteur de cette fois-ci) ; assignation du son 2 ; lecture. La conception pilotée par table laisse quatre choses qu'un jeu ajoute en grandissant : un `FX_COUNT` qui suit les effets, un volume principal (`sfx_volume`) pour un écran d'options, `music_start`/`music_fade_*` à ses changements de scène, et `pause_all_channels()` à son écran de pause. Le gestionnaire est ici un en-tête de simples fonctions ; le [chapitre 14](14-multi-file-projects.fr.md) montre comment en faire une bibliothèque.

## Ce que coûte le son : la ROM

Le son est la plus grosse part de la taille d'une cartouche. Un `.vsnd` se compose d'un en-tête de 12 octets et de **4 octets par échantillon** (gauche et droite sur 16 bits), à 44 100 échantillons par seconde : **176 400 octets par seconde de son**, en mono comme en stéréo. Les quatre sons de ce chapitre, tirés du `obj/` de la compilation :

| Fichier | Échantillons | Secondes | Octets du `.vsnd` |
|---|---|---|---|
| `beep.vsnd` | 6 615 | 0,15 | 26 472 |
| `jump.vsnd` | 11 025 | 0,25 | 44 112 |
| `explosion.vsnd` | 30 869 | 0,70 | 123 488 |
| `music.vsnd` | 158 760 | 3,60 | 635 052 |
| total | | | 829 124 |

et la cartouche de `beep.c`, qui ne joue que le bip, fait 832 352 octets (`bin/beep.v32`), dont le programme représente 3 100 octets (`obj/beep.vbin`) : la cartouche, ce sont les sons. Deux leçons. D'abord, **chaque `#sound` va dans la ROM, utilisé ou non** : `beep.c` inclut `sounds.h`, donc il transporte la musique qu'il ne joue jamais ; limitez les indications d'un programme aux sons qu'il utilise. Ensuite, **une minute de musique fait 10,6 Mo**. Une cartouche peut contenir jusqu'à 256 millions d'échantillons (environ 97 minutes), donc la limite n'est pas celle de la console mais la taille de votre téléchargement, et les leviers habituels sont des boucles courtes, la répétition d'une phrase courte au lieu de l'enregistrement d'une longue, des effets limités à une fraction de seconde, et un même son réutilisé à plusieurs vitesses (une explosion lente et une rapide sont une seule ressource).

## De la musique avec V32SYNTH

La section précédente s'est terminée sur le coût de la musique enregistrée : 176 400 octets par seconde. La plupart des musiques de jeu sont quelques instruments qui jouent des notes, et une note, c'est une hauteur, une durée et un instrument : une poignée d'octets, pas une seconde d'échantillons. **V32SYNTH** est un petit synthétiseur de sons, partagé par tous les langages des outils v32, qui joue la musique de cette façon. Vous écrivez la musique dans un fichier texte, un fichier **`.tone`** ; le compilateur le transforme en une table de notes en ROM plus un court son en boucle par forme d'onde ; et un lecteur d'environ 3 Ko, appelé une fois par trame, joue les notes sur des canaux du SPU. Le SPU fait toujours tout le mixage : le synthétiseur ne fait que lancer des sons et régler leur volume et leur vitesse, comme les programmes de ce chapitre, mais soixante fois par seconde.

L'exemple se trouve dans [`examples/ch09-sound/synth/`](examples/ch09-sound/synth/) : `tune.tone`, `synth.c` et un `Makefile`. Il joue un même air de deux façons, sous forme de notes V32SYNTH et sous forme d'un `.vsnd` enregistré à partir du même fichier, et passe de l'un à l'autre avec A, pour que vous puissiez entendre qu'ils sont identiques et voir ce que coûte chacun.

### Le fichier .tone

`tune.tone` a sept instruments, un morceau en boucle de huit mesures et deux effets sonores :

```
tempo 140

instrument lead  wave=pulse25  vol=0.40 adsr=1,8,0.6,8 vibrato=0.15,6,14
instrument bass  wave=nestri   vol=0.60 adsr=0,4,0.8,3
instrument kick  wave=sine     vol=0.70 adsr=0,10,0,0 slide=-1.6 pitch=c3
instrument hat   wave=noise    vol=0.15 adsr=0,3,0,0 pitch=c8
...

song theme loop
1: @lead o5 l8 e g >c4< b g e d | c d e g a4 g e | f a >c4< a f e d | d e f g b4 a g
2: @harm o4 l4 [c e c e a >c< a >c< f a f a g b g b]2
3: @bass o2 l8 [[c c >c< c]2 [a a >a< a]2 [f f >f< f]2 [g g >g< g]2]2
4: @kick l4 [c r c r]8
...
end

sfx coin
1: @chime o6 l32 b >e8
end
```

Un **instrument** est une forme d'onde (sinusoïde, triangle, le triangle 4 bits à la NES `nestri`, dent de scie, carré, deux impulsions étroites et deux bruits, et huit douces, plus moelleuses : `epiano`, `organ`, `strings`, `reed`, `flute`, `brass`, `marimba`, `choir`) avec un volume et une enveloppe : `adsr=1,8,0.6,8` monte en 1 trame, redescend en 8 jusqu'à 60 %, se maintient tant que dure la note et s'éteint en 8 trames après elle. `vibrato`, `slide` (la grosse caisse est une sinusoïde qui glisse rapidement vers le bas) et `pitch` (chaque note du charleston joue en `c8`, donc une ligne de batterie n'est qu'un rythme) le façonnent davantage. Un **song** compte jusqu'à huit lignes de canal en **MML**, le langage de notes des vieux ordinateurs : `c d e f g a b` sont les notes, `8` une croche, `>` et `<` montent et descendent d'une octave, `l8` fixe la durée par défaut, `[ ... ]2` répète, `|` ne sert qu'à la lecture. Un **sfx** est la même chose, joué sur ses propres voix par-dessus la musique. Le format complet, chaque clé et chaque commande MML, se trouve dans `docs/SYNTH.md` du projet v32cc.

### #tone et le lecteur

Une seule indication fait entrer le fichier :

```c
#tone tunes "tune.tone"
```

Le compilateur lit `tune.tone` (une erreur nomme le fichier et la ligne), écrit les formes d'onde qu'il utilise sous la forme `v32synth_<wave>.wav` à côté et ajoute un `#sound` pour chacune, met les notes dans une table en ROM, inclut `<v32synth.h>`, et définit un nom pour chaque morceau, effet et instrument : `tunes_theme`, `tunes_coin`, `tunes_jump`, `tunes_lead` et ainsi de suite. Ensuite :

```c
int main( void )
{
    synth_play( tunes_theme );               // lancer le morceau sur les voix de musique
    while( 1 )
    {
        select_gamepad( 0 );
        if( gamepad_button_b() == 1 ) synth_sfx( tunes_coin );   // un effet, par-dessus la musique
        if( gamepad_button_x() == 1 ) synth_sfx( tunes_jump );
        synth_update();                      // faire avancer chaque voix d'une trame
        // ... dessiner ...
        end_frame();
    }
}
```

`synth_update()` est le lecteur : une fois par trame, il fait avancer chaque voix d'une trame, lance les notes qui commencent, et écrit le volume de l'enveloppe et la hauteur (avec vibrato et glissements) dans son canal. Oubliez-le et rien ne joue après la première note. Les autres appels sont `synth_stop(cue)`, `synth_stop_music()`, `synth_playing(cue)` et `synth_music_playing()` pour l'état, `synth_volume(0..15)` pour un écran d'options, avec `synth_volume_music`, `synth_volume_sfx` et `synth_volume_voice(voice, v)` pour la musique, les effets ou une seule voix (ces fonctions et les ondes douces nécessitent v32cc `20261220-dev` ou plus récent), et `synth_note(voice, instrument, note, frames, volume)` pour jouer une note depuis le code.

Le lecteur possède **les canaux 4 à 15** : huit voix pour la musique, quatre pour les effets (un effet prend la suivante des quatre, donc les effets se chevauchent comme ceux d'un [canal pour chaque sorte d'effet](#un-canal-pour-chaque-sorte-deffet)). Les canaux 0 à 3 sont à vous, gardez donc `play_sound_in_channel` sur eux ; `play_sound` prend le premier canal arrêté, donc il utilise d'abord 0 à 3, mais quand ceux-ci sont occupés il prend un canal inactif du synthétiseur, et la note suivante du synthétiseur sur ce canal arrête votre son. Dans un programme qui utilise les deux, donnez à chaque son enregistré un canal entre 0 et 3.

### Le même air, enregistré

Le jumeau enregistré est fabriqué à partir du même fichier. `MEDIAtoVIRCON`, qui convertit images et WAV pour la cartouche, joue aussi les fichiers `.tone` (et importe le MIDI, voir plus bas) :

```sh
$ MEDIAtoVIRCON -o obj/tune.wav tune.tone        # le premier morceau, un passage : 13,72 s
$ MEDIAtoVIRCON -o tune.vsnd tune.tone           # ou directement au format de la cartouche
$ MEDIAtoVIRCON --song theme --loops 2 -o long.wav tune.tone
```

La sortie est l'audio propre du synthétiseur, échantillon pour échantillon : le WAV est ce que le lecteur produirait sur la console. `synth.c` le charge avec `#sound SND_TUNE "obj/tune.wav"` et le fait boucler sur le canal 0 avec un début de boucle à 0, puisqu'un passage d'un morceau en boucle se raccorde proprement à son propre début. Le `Makefile` produit d'abord `obj/tune.wav`, puis compile comme d'habitude :

```sh
$ cd examples/ch09-sound/synth && make          # obj/tune.wav, puis v32cc et ./Make.sh : bin/synth.v32
```

(Sans `MEDIAtoVIRCON`, le `v32tone` de v32lua produit le même fichier : `make MEDIA_WAV='v32tone render tune.tone theme obj/tune.wav'`.)

### Ce que coûte chacun

Mesuré sur cet exemple : la cartouche avec seulement l'air synthétisé, avec seulement l'enregistrement, et le temps CPU par trame dans `v32sim` (`--frame-stats`) :

| | V32SYNTH | `.vsnd` enregistré |
|---|---|---|
| le morceau en ROM | 3 000 octets de notes | 2 419 632 octets (13,72 s) |
| les formes d'onde | 21 600 octets (dont 16 400 pour l'onde de bruit) | aucune |
| la cartouche (`synth.c` avec l'un ou l'autre) | 38 708 octets | environ 2,42 Mo |
| CPU par trame | environ 1 900 cycles (0,7 % de 250 000) | aucun : le SPU le joue |
| changer le tempo, le volume, les instruments | dans le `.tone`, ou à l'exécution | l'enregistrer de nouveau |
| ce que cela peut donner | du chiptune et des sons doux : les formes d'onde fixes du synthétiseur | n'importe quoi : voix, vrais instruments |

L'air synthétisé est environ **60 fois plus petit**, et un morceau plus long ne coûte que ses notes : deux fois plus de musique, c'est quelques Ko de plus, contre 2,4 Mo de plus enregistrés. Son prix, ce sont les 1 900 cycles par trame (le texte à l'écran de l'exemple coûte environ sept fois plus) et le son : des ondes carrées et du bruit, pas un orchestre. Un jeu peut avoir les deux : le synthétiseur pour la musique et les effets, un enregistrement pour une voix ou un jingle qui doit sonner vrai, sur les canaux 0 à 3.

### MIDI

La musique écrite dans un séquenceur peut arriver sous forme de fichier MIDI standard. `MEDIAtoVIRCON` le transforme en un `.tone` que vous pouvez modifier :

```sh
$ MEDIAtoVIRCON song.mid                         # song.tone, morceau "main", à côté de song.mid
$ MEDIAtoVIRCON --grid 32 --voices 6 song.mid    # grille de notes plus fine, au plus 6 canaux
```

Les notes sont arrondies à la grille (16 = doubles croches), les accords sont répartis sur des canaux (une note à la fois chacun), et chaque note reçoit un instrument de départ deviné à partir de son programme General MIDI (le canal de batterie devient grosse caisse, caisse claire, charleston et tom) ; ouvrez le `.tone`, choisissez de meilleures ondes et enveloppes, et intégrez-le avec `#tone` comme n'importe quel autre. `MEDIAtoVIRCON song.mid -o song.wav` en donne un aperçu.

## Erreurs courantes

**Jouer à chaque trame où un bouton est enfoncé.** La manette indique le *nombre de trames* depuis lequel le bouton est enfoncé ([chapitre 8](08-input.fr.md#ce-que-renvoie-une-lecture)), donc `if( gamepad_button_a() > 0 )` est vrai pendant tout l'appui. `held.c` le fait exprès, dans un mode que vous pouvez changer avec B. Maintenez A vingt trames dans le mauvais mode :

![held.c dans le mauvais mode : 20 appels à play_sound, le dernier a renvoyé -1, les 16 canaux en lecture](images/ch09-held-wrong.png)

Vingt appels, seize canaux pris par la même explosion, et l'appel suivant (et tout autre son, venant de n'importe où ailleurs dans le jeu) reçoit -1 jusqu'à ce que les premiers se terminent. Dans le bon mode (`== 1`), le même maintien donne un seul appel et un seul canal :

![held.c dans le bon mode : un appel, un canal en lecture](images/ch09-held-right.png)

Pour un son qui *doit* se répéter tant que le bouton est maintenu (une mitrailleuse), comptez les trames et jouez toutes les n trames, ou utilisez `pad_repeat`.

**Oublier le drapeau de boucle.** La musique joue une fois et s'arrête. La boucle, c'est `set_sound_loop( true )` sur le son **avant** la lecture (`Play` la copie dans le canal) ; `select_sound` d'abord, sinon vous réglez la boucle du dernier son sélectionné.

**Supposer qu'un canal est libre.** `play_sound` renvoie -1 quand il n'y en a pas, et un jeu qui ignore la valeur de retour perd des sons en silence. Donnez aux sons importants leurs propres canaux, et n'utilisez `play_sound` que pour les sons mineurs dont la perte n'a pas d'importance.

**Jouer un son différent sur un canal occupé.** `play_sound_in_channel` sur un canal en lecture relance l'ancien son ; arrêtez d'abord le canal ([voir plus haut](#play_sound_in_channel)).

**Faire confiance au canal sélectionné.** Les accesseurs de `audio.h` le changent ([voir plus haut](#interroger-un-canal--get_channel_state)) ; sélectionnez avant chaque mutateur.

**Laisser le volume et la vitesse de la dernière fois.** Ils appartiennent au canal et restent ([voir plus haut](#un-canal-garde-ce-que-vous-lui-avez-donné)), donc un effet à hauteur variable suivi d'un effet fixe sur le même canal hérite de la variation, sauf s'il règle de nouveau la vitesse.

**Lancer la musique à chaque tour de la boucle principale.** `music_start` dans `update` relance le morceau à chaque trame ; il a sa place dans le changement de scène. Il en va de même pour tout son ponctuel : lancez-le à partir de l'*événement*, pas de l'*état*.

**Du son pendant la pause.** Le SPU continue quand votre jeu cesse de se mettre à jour. Appelez `pause_all_channels()` en mettant en pause et `resume_all_channels()` en reprenant.

**La saturation.** Un volume de 8.0 sur un échantillon fort, ou seize canaux à 1.0 à la fois, dépasse la plage d'un échantillon de 16 bits et distord. Équilibrez les effets sous 1.0 et la musique plus bas que les effets, et n'utilisez le volume global que pour le réglage du joueur.

## Résumé

- Le SPU a **16 canaux** qui jouent des **sons** de la cartouche, à 44 100 Hz, en stéréo 16 bits ; le son -1 est celui du BIOS. Le son est produit au début de chaque trame, donc les commandes s'entendent à partir de la trame suivante.
- Un son s'ajoute à la cartouche avec `#sound NAME "file.wav"`, converti par `wav2vircon` à **4 octets par échantillon**, que le WAV soit mono ou stéréo ; chaque `#sound` va dans la ROM.
- `play_sound( id )` prend le premier canal arrêté et **le renvoie, ou -1** quand tous sont occupés. `play_sound_in_channel( id, c )` joue sur un canal que vous nommez, mais **un canal occupé garde son ancien son** : `stop_channel` d'abord.
- **Le volume (0.5 par défaut), la vitesse (la hauteur, 1.0 par défaut) et la position appartiennent au canal** et persistent ; **le drapeau de boucle et les points de boucle appartiennent au son** et sont copiés dans le canal à la lecture. Le résultat est le volume `global x channel`.
- `stop_channel`, `pause_channel`, `play_channel` (qui reprend), et les trois fonctions `_all_channels` contrôlent la lecture ; `get_channel_state` renvoie `0x40` arrêté, `0x41` en pause ou `0x42` en lecture, et **sélectionne le canal comme effet de bord**.
- Les effets : déclencher sur l'**événement**, varier un peu la hauteur avec `rand`, et donner à chaque **sorte** d'effet un canal, fixé dans une table. La musique : un son en boucle sur son propre canal, lancé et estompé aux changements de scène.
- Un `sfx.h` fait d'une table d'effets, de `sfx_play` et de fonctions de musique garde les canaux et les niveaux hors du code du jeu. Le son coûte 176 400 octets de ROM par seconde.
- **V32SYNTH** joue la musique sous forme de notes : `#tone NAME "file.tone"`, `synth_play`/`synth_sfx`, et `synth_update()` une fois par trame, sur les canaux 4 à 15. Un morceau de 13,7 s fait 3 Ko de notes plus 22 Ko de formes d'onde au lieu de 2,4 Mo, pour environ 1 900 cycles par trame. `MEDIAtoVIRCON` enregistre un `.tone` en WAV ou VSND et importe le MIDI.

Ensuite : trois jeux complets. Le [chapitre 10](10-tutorial-pong.fr.md) construit Pong, avec un rebond, un jingle de score et une pause, sur le gestionnaire de ce chapitre.

---

← [8. Les entrées](08-input.fr.md) · [Index](README.fr.md) · [10. Tutoriel : Pong](10-tutorial-pong.fr.md) →
