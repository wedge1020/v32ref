[English](11-sound.md) | [Español](11-sound.es.md) | **Français**

# 11. Son

La puce sonore de la console joue des sons enregistrés dans la cartouche, sur 16 canaux à la fois. La musique et les effets sont en général des fichiers WAV. L'autre voie est la musique écrite en notes et jouée par V32SYNTH, qui occupe une petite partie de la place en cartouche. Ce chapitre montre les deux, avec les exemples de [examples/ch11-sound/](examples/ch11-sound/).

![Une ligne de commandes, le volume de la musique, et seize cases numérotées de 0 à 15, les cases 14 et 15 allumées](images/ch11-sound.png)

## Sommaire

- [Fichiers sonores](#fichiers-sonores)
- [Jouer un son](#jouer-un-son)
- [Canaux](#canaux)
- [Musique](#musique)
- [Pause, volume et fondu](#pause-volume-et-fondu)
- [Le volume et la vitesse restent sur le canal](#le-volume-et-la-vitesse-restent-sur-le-canal)
- [La musique en notes : tone et Synth](#la-musique-en-notes--tone-et-synth)
- [Vérifier le son sans écouter](#vérifier-le-son-sans-écouter)

## Fichiers sonores

```csharp
#sound Theme "assets/theme.wav"
#sound Shoot "assets/shoot.wav"
#sound Boom "assets/boom.wav"
```

`#sound Name "file.wav"` met un son dans la cartouche, et `Name` est son numéro, un `int` : 0, 1, 2 dans l'ordre des lignes. Le WAV doit être en 16 bits à 44100 échantillons par seconde, mono ou stéréo ; la construction le convertit avec `wav2vircon`. La console stocke tous les sons en stéréo 16 bits, 176 400 octets par seconde, gardez donc des enregistrements courts.

## Jouer un son

Les appels sont dans la classe `Audio` :

| Appel | Effet |
|---|---|
| `PlaySound(sound)` | joue sur le premier canal arrêté et renvoie son numéro, ou -1 si tous sont occupés |
| `PlaySoundInChannel(sound, channel)` | joue sur ce canal, depuis le début du son |
| `StopChannel(channel)`, `StopAll()` | arrête un canal, ou tous |
| `PauseChannel(channel)`, `ResumeChannel(channel)` | retient un canal où il est, et reprend |
| `IsPlaying(channel)` | vrai tant que le canal joue |
| `SelectChannel(channel)` | choisit le canal des deux appels suivants |
| `SetChannelVolume(v)` | 0 silence, 1 tel qu'enregistré, 2 deux fois plus fort |
| `SetChannelSpeed(s)` | 2 est deux fois plus rapide et une octave plus haut, 0.5 une octave plus bas |
| `SetGlobalVolume(v)` | le volume de l'ensemble |
| `SelectSound(sound)`, `SetSoundLoop(true)` | font boucler un son |

Chacun revient aussitôt : le son joue pendant que le jeu continue.

## Canaux

Un canal joue un son à la fois. Le choix du canal dépend du son :

- **N'importe quel canal libre** (`PlaySound`) pour des effets courts qui peuvent se chevaucher, comme les tirs : deux tirs rapprochés jouent sur deux canaux, tous deux jusqu'au bout.
- **Un canal à soi** (`PlaySoundInChannel`) pour un effet qui doit recommencer plutôt que s'empiler, et pour la musique, que rien d'autre ne doit interrompre.

[sound.cs](examples/ch11-sound/sound.cs) fait les deux, et change un peu la vitesse de chaque tir pour que vingt tirs ne sonnent pas comme un seul répété :

```csharp
// any free channel, a little faster or slower every time
static void Effect(int sound)
{
    int channel = Audio.PlaySound(sound);
    if (channel < 0) return;                        // all 16 are busy
    Audio.SelectChannel(channel);
    Audio.SetChannelVolume(0.5f);
    Audio.SetChannelSpeed(0.9f + 0.2f * Rng.NextSingle());
}
```

```csharp
if (Gamepad.IsPressed(Button.A)) Effect(Shoot);
if (Gamepad.IsPressed(Button.B))                // its own channel: it restarts
    Audio.PlaySoundInChannel(Boom, BoomChannel);
```

## Musique

La musique est un son qui boucle, sur un canal qui lui est réservé. Le bouclage est une propriété du **son**, que le canal prend au démarrage, réglez-la donc avant de jouer :

```csharp
static void StartMusic()
{
    Audio.SelectSound(Theme);
    Audio.SetSoundLoop(true);                       // before the sound starts
    Audio.PlaySoundInChannel(Theme, MusicChannel);
    s_paused = s_fading = false;
    if (s_volume < 0.1f) s_volume = 0.6f;
    SetMusicVolume();
}
```

`PlaySound` prend le premier canal arrêté en comptant à partir de 0, la musique sur le canal 15 reste donc hors de son chemin. Une boucle repart du premier échantillon : découpez le fichier de musique pour que sa fin s'enchaîne avec son début.

## Pause, volume et fondu

Un écran de pause met la musique en pause au lieu de l'arrêter, pour qu'elle reprenne à la même note. Le programme retient dans quel état il est, puisque `IsPlaying` est faux pour un canal en pause :

```csharp
if (Gamepad.IsPressed(Button.X))
{
    s_paused = !s_paused;
    if (s_paused) Audio.PauseChannel(MusicChannel);
    else Audio.ResumeChannel(MusicChannel);
}
```

Le volume se règle sur le canal sélectionné :

```csharp
static void SetMusicVolume()
{
    Audio.SelectChannel(MusicChannel);
    Audio.SetChannelVolume(s_volume);
}
```

Un fondu de sortie le baisse un peu à chaque trame et arrête le canal à la fin :

```csharp
if (s_fading)
{
    s_volume -= 0.01f;                          // one step a frame
    if (s_volume <= 0)
    {
        s_volume = 0;
        s_fading = false;
        Audio.StopChannel(MusicChannel);
    }
    SetMusicVolume();
}
```

## Le volume et la vitesse restent sur le canal

Un canal garde son volume et sa vitesse quand son son se termine et quand le suivant démarre. Après un effet joué à demi-vitesse pour un choc grave, le son suivant qui tombe sur ce canal est lui aussi à demi-vitesse. Avec `PlaySound`, qui choisit le canal pour vous, réglez les deux à chaque fois, comme le fait `Effect` ; ou donnez à chaque effet spécial son propre canal.

Gardez les effets en dessous de 1 pour que plusieurs à la fois ne saturent pas, et la musique plus bas encore.

## La musique en notes : tone et Synth

**V32SYNTH** est un petit synthétiseur que partagent les outils v32. Vous écrivez la musique dans un fichier texte, un fichier `.tone`, et vous le nommez dans le programme :

```csharp
#tone Music "tune.tone"
```

v32csharp transforme le fichier en une table de notes dans la cartouche et un court son en boucle par forme d'onde (il les écrit en `v32synth_<wave>.wav` à côté du fichier `.tone` et les ajoute lui-même à la cartouche ; aucun Makefile n'est nécessaire). Chaque instrument, morceau et effet du fichier devient un membre de `Music`. Voici une partie de [tune.tone](examples/ch11-sound/tune.tone) :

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

Un **instrument** est une forme d'onde, un volume et une enveloppe (`adsr` : attaque, déclin, niveau de maintien, relâchement). Un **morceau** (`song`) a jusqu'à huit lignes de canal jouées ensemble : `c d e f g a b` sont des notes, un nombre après l'une est sa durée (`8` une croche), `o5` fixe l'octave, `>` et `<` montent et descendent d'une, `[ ... ]2` répète. Un **sfx** est un court morceau joué par-dessus la musique.

[synth.cs](examples/ch11-sound/synth.cs) le pilote avec la classe `Synth` :

```csharp
if (Gamepad.IsPressed(Button.Start))
{
    if (Synth.IsMusicPlaying()) Synth.StopMusic();
    else Synth.Play(Music.theme);
}
if (Gamepad.IsPressed(Button.A)) Synth.Sfx(Music.coin);
if (Gamepad.IsPressed(Button.B)) Synth.Sfx(Music.jump);
if (Gamepad.IsPressed(Button.X))
{
    s_leadMuted = !s_leadMuted;
    Synth.VolumeVoice(1, s_leadMuted ? 0 : 15);     // voice 1 is the tune
}
if (Gamepad.IsPressed(Button.Y))                    // one note from the program
{
    Synth.Note(8, Music.chime, s_note, 20, 12);
    s_note = s_note < 72 ? s_note + 2 : 60;
}
if (Gamepad.IsPressed(Button.L) && s_volume > 0) Synth.VolumeMusic(--s_volume);
if (Gamepad.IsPressed(Button.R) && s_volume < 15) Synth.VolumeMusic(++s_volume);
```

| Appel | Effet |
|---|---|
| `Play(song)`, `StopMusic()`, `IsMusicPlaying()` | la musique ; un morceau `loop` se répète jusqu'à l'arrêt |
| `Sfx(effect)` | un effet par-dessus la musique ; plusieurs peuvent se chevaucher |
| `Stop(cue)`, `IsPlaying(cue)` | un morceau ou un effet |
| `Note(voice, instrument, note, frames, volume)` | une note sur la voix 1 à 12 ; `note` est un numéro MIDI (60 est le do central), volume de 0 à 15 |
| `Volume(level)`, `VolumeMusic(level)`, `VolumeSfx(level)` | tout, les voix de musique (1 à 8), les voix d'effets (9 à 12) ; de 0 à 15 |
| `VolumeVoice(voice, level)` | une voix ; 0 la rend muette pendant que sa partie continue |

Le synthétiseur avance d'une trame à chaque `Time.EndFrame()` (ou `Time.Wait`), une boucle qui ne l'appelle pas laisse donc la musique immobile.

Il utilise les **canaux 4 à 15**. Jouez vos propres fichiers WAV sur les canaux 0 à 3, pour que les notes du synthétiseur et vos sons ne se coupent pas mutuellement : `PlaySound` prend le premier canal arrêté, qui est l'un de ceux-là tant que pas plus de quatre de vos sons se chevauchent.

Dans la cartouche, le morceau de l'exemple représente quelques milliers d'octets de notes et six minuscules formes d'onde, et la cartouche entière fait environ 75 Ko. Les mêmes 13,7 secondes enregistrées en WAV feraient 2,4 Mo. Le prix est un peu de temps CPU à chaque trame, et la sonorité des ondes carrées, triangulaires et du bruit. Un enregistrement peut sonner comme n'importe quoi.

## Vérifier le son sans écouter

`v32sim --audio=FILE` écrit dans un fichier WAV tout ce que le programme joue, une exécution scriptée peut donc être vérifiée dans un éditeur de son ou par un script :

```sh
v32sim -r -q --fast --max-frames=900 \
    --input='A@120-121,A@125-126,B@200-201,X@300-301,X@420-421,L@480-481,L@490-491,L@500-501,Y@600-601,START@800-801' \
    --audio=sound.wav bin/sound.v32
```

Dans cette exécution, la musique démarre aussitôt, les deux tirs et l'explosion s'y ajoutent, c'est le silence pendant la pause de la trame 300 à la trame 420, son niveau est divisé par deux après trois appuis sur L, elle s'éteint en fondu environ une demi-seconde après Y, et START la ramène.

---

← [10. Entrées](10-input.fr.md) · [Index](README.fr.md) · [12. Tutoriel : Pong](12-tutorial-pong.fr.md) →
