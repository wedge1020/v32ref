[English](12-sound.md) | [Español](12-sound.es.md) | **Français**

# 12. Son

La puce sonore de Vircon32 (le SPU) a un modèle simple : les **sons** sont des données de la cartouche, les **canaux** les jouent,
et il y a 16 canaux. Tout ce qu'un jeu fait avec le son revient à choisir un canal, lui donner un son, un volume et une
vitesse, et lui dire de jouer. Ce chapitre explique ce modèle, puis construit le **`Sound`** de la bibliothèque (un effet sur une réserve
partagée de canaux) et sa classe **`Music`** (une piste en boucle sur un canal à elle), et mesure ce que fait réellement une lecture sur la puce.

Il vous faut le [chapitre 9](09-game-loop-and-scenes.fr.md) (les scènes) et le [chapitre 11](11-input.fr.md) (les boutons qui déclenchent les sons). Le
SPU est décrit en entier dans le [chapitre 10 de v32as](../v32as/10-sound.fr.md) et dans la [référence de l'assembleur](../asmref.fr.md#spu). Les programmes se trouvent dans
[`examples/ch12-sound/`](examples/ch12-sound/), avec les quatre sons produits par `make_assets.py`. Compilez chacun avec
`v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`.

## Sommaire

- [Le modèle du SPU](#le-modèle-du-spu)
- [Une classe de son](#une-classe-de-son)
- [Musique et boucles](#musique-et-boucles)
- [La musique sous forme de notes : V32SYNTH](#la-musique-sous-forme-de-notes--v32synth)
- [Assembler le tout](#assembler-le-tout)

## Le modèle du SPU

Trois idées.

Les **sons** sont des ressources. Vous nommez un fichier WAV avec une indication `#sound` (`#sound Blip "assets/blip.wav"`), et le script de
compilation exécute l'outil officiel `wav2vircon`, qui accepte le **PCM 16 bits à 44 100 Hz**, mono ou stéréo (un son dans un autre format passe par le convertisseur communautaire [MEDIAtoVIRCON](04-the-build-pipeline.fr.md#autres-formats-de-médias--mediatovircon)). Comme pour les textures, le nom devient un
`#define` contenant le numéro du son (0, 1, 2... dans l'ordre). Une cartouche contient jusqu'à 1 024 sons ; le son -1 est celui du BIOS.

Les **canaux** jouent les sons. Il y en a 16 (numérotés de 0 à 15) ; chacun est *arrêté*, *en lecture* ou *en pause*, et a un son assigné, un
**volume** (de 0 à 8, 0,5 par défaut), une **vitesse** (1.0 = hauteur normale ; 2.0 joue une octave plus haut et deux fois plus vite ; la vitesse change aussi
la durée, puisqu'il s'agit de la lecture des mêmes échantillons), une position en échantillons et un drapeau de boucle. Jouer un son, c'est :
l'assigner à un canal (**possible uniquement quand le canal est arrêté**), fixer le volume et la vitesse, lancer la lecture. Le niveau sonore final est le volume du canal multiplié par le
volume global (de 0 à 2).

**La boucle** est une propriété du *son*, copiée dans le canal quand celui-ci commence à jouer : un son a un drapeau de boucle et deux **points
de boucle** (des positions d'échantillon, incluses). Une boucle plus courte que le son vous permet de jouer une introduction une fois puis de répéter un corps.

Deux autres faits façonnent le code :

* Les commandes ne s'entendent pas immédiatement. Le SPU produit l'audio d'une trame au **début** de la trame, à partir de l'état dans lequel vous l'avez
  laissé, donc un son que vous lancez à la trame N s'entend à partir de la trame N+1. À 735 échantillons par trame, c'est imperceptible.
* Beaucoup de fonctions du SDK agissent sur **« le canal sélectionné »** (`set_channel_volume`, `set_channel_speed`, ...) et certaines des
  autres sélectionnent un canal comme effet de bord (`get_channel_state(c)`, `play_channel(c)`). La sélection est un état global, donc une
  bibliothèque ne doit jamais en dépendre. Les fonctions de `sound.hpp` basées sur le SDK sélectionnent toujours ce dont elles ont besoin juste avant de l'utiliser.

### Ce qu'écrit vraiment une lecture

`sound.cpp` joue un bip à chaque appui sur A. La trace du SPU de v32sim (`--spu-trace=FILE`, puis `--trace-dump=FILE`) liste chaque
écriture dans les ports du SPU au cours de la trame :

La sortie ci-dessous est celle de l'ensemble de [`sound.cpp`](examples/ch12-sound/sound.cpp), reproduit ici en entier pour que rien n'en reste caché :

<details>
<summary>Le programme entier : <code>sound.cpp</code></summary>

```cpp
// sound.cpp : des effets sonores sur la réserve partagée de canaux.  A : bip, B : pièce à une hauteur aléatoire,
// X : un long balayage (il garde son canal occupé), Y : quinze bips à la fois.  Les seize canaux
// sont dessinés sous forme de carrés : gris arrêté, vert en lecture, jaune en pause.

#title "Ch 12: sound effects"
#version 1.0
#sound Blip "assets/blip.wav"
#sound Coin "assets/coin.wav"
#sound Long "assets/long.wav"

#include "../lib/gamelib.hpp"

Sound blip(Blip, 1.0);
Sound coin(Coin, 0.8);
Sound sweep(Long, 0.7);

class SoundScene : public Scene {
public:
    Text t;
    int lastChannel;       // ce qu'a renvoyé le dernier play()
    int dropped;           // les lectures qui ont trouvé tous les canaux occupés

    SoundScene() : t(), lastChannel(-2), dropped(0) {}

    void note(int channel) {
        lastChannel = channel;
        if (channel < 0) dropped++;
    }

    void update() {
        Gamepad &pad = game->pad1;
        if (pad.pressed(BtnA)) note(blip.play());
        if (pad.pressed(BtnB)) note(coin.playAtSpeed(0.7 + game->random.unit() * 0.8));
        if (pad.pressed(BtnX)) note(sweep.play());
        if (pad.pressed(BtnY)) {
            for (int i = 0; i < 15; i++) note(sweep.play());
        }
    }

    void draw() {
        t.draw(20, 20, "A: BLIP   B: COIN (RANDOM PITCH)");
        t.draw(20, 44, "X: LONG SWEEP   Y: 15 SWEEPS");
        t.draw(20, 90, "CHANNELS (0 = MUSIC, 1..15 = EFFECTS)");
        for (int c = 0; c < 16; c++) {
            int state = get_channel_state(c);
            int color = color_darkgray;
            if (state == channel_playing) color = color_green;
            if (state == channel_paused)  color = color_yellow;
            fillRect(20 + c * 36, 120, 30, 30, color);
            t.number(24 + c * 36, 160, c);
        }
        t.draw(20, 220, "LAST PLAY RETURNED");  t.number(300, 220, lastChannel);
        t.draw(20, 246, "DROPPED (ALL BUSY)");  t.number(300, 246, dropped);
    }
};

void main() {
    Game game;
    game.run(new SoundScene());
}
```

</details>

```text
W 0x300 SPU_Command = 0x00000032 (50)            stop the channel (a no-op for a stopped one)
W 0x303 SPU_SelectedChannel = 0x00000001 (1)
W 0x309 SPU_ChannelAssignedSound = 0x00000000 (0)  give channel 1 sound 0
W 0x303 SPU_SelectedChannel = 0x00000001 (1)
W 0x30A SPU_ChannelVolume = 0x3F800000 (1065353216)  1.0 as a float's bits
W 0x30B SPU_ChannelSpeed = 0x3F800000 (1065353216)   1.0
W 0x302 SPU_SelectedSound = 0x00000000 (0)
W 0x305 SPU_SoundPlayWithLoop = 0x00000000 (0)       not looping
W 0x303 SPU_SelectedChannel = 0x00000001 (1)
W 0x300 SPU_Command = 0x00000030 (48)            play the selected channel
```

Rien de plus : un effet sonore, ce sont dix écritures de ports. (Après elles, la trace montre 16 écritures de `SPU_SelectedChannel` à chaque trame :
c'est l'affichage des canaux de la démo elle-même, qui appelle `get_channel_state(c)` pour chaque canal afin de colorer un carré.)

## Une classe de son

Deux petites pièces. D'abord l'allocateur de canaux : la bibliothèque répartit les canaux par rôle. **Le canal 0 est celui de la musique**, **les canaux 1 à
15 forment une réserve partagée par tous les effets**, et un nouvel effet prend le premier canal arrêté :

```cpp
enum SoundLayout {
    MusicChannel = 0,
    FirstEffectChannel = 1,
    LastEffectChannel = 15
};

// Le premier canal arrêté dans first..last, ou -1 quand tous sont occupés.
int findFreeChannel(int first, int last) {
    for (int c = first; c <= last; c++) {
        if (get_channel_state(c) == channel_stopped) return c;
    }
    return -1;
}

// Lance le son « id » sur le canal c, depuis le début, avec le volume, la vitesse et la boucle donnés.
// (La boucle est une propriété du SON que le canal copie quand il commence à jouer.)
void startOnChannel(int c, int id, float volume, float speed, bool loop) {
    stop_channel(c);                 // le son d'un canal ne peut changer que lorsqu'il est arrêté
    assign_channel_sound(c, id);
    select_channel(c);
    set_channel_volume(volume);
    set_channel_speed(speed);
    select_sound(id);
    set_sound_loop(loop);
    play_channel(c);
}
```

`startOnChannel` est la séquence de la trace : arrêter (pour que l'assignation soit permise), assigner, sélectionner, volume et vitesse,
sélectionner le son, fixer son drapeau de boucle, jouer. Tout cela, ce sont de simples appels au SDK ; la classe ne cache pas le SPU, elle nomme les étapes.

Un **`Sound`** est alors une minuscule valeur : un identifiant, un volume et une vitesse.

```cpp
class Sound {
public:
    int id;            // le numéro donné par une indication « #sound »
    float volume;      // de 0 à 8, 1.0 = tel qu'enregistré
    float speed;       // 1.0 = hauteur normale, 2.0 = une octave plus haut (et deux fois plus rapide)

    Sound(int soundId = -1, float vol = 1.0) : id(soundId), volume(vol), speed(1.0) {}

    // Joue sur le premier canal d'effet libre et le renvoie, ou -1 quand tous les canaux sont occupés
    // (le son est alors abandonné, ce qu'un jeu attend d'un effet).
    int play() const { return playAtSpeed(speed); }

    // La même chose avec une autre hauteur pour cette seule lecture (une petite variation rend les répétitions vivantes).
    int playAtSpeed(float s) const {
        int c = findFreeChannel(FirstEffectChannel, LastEffectChannel);
        if (c < 0) return -1;
        startOnChannel(c, id, volume, s, false);
        return c;
    }
};
```

`play()` renvoie le canal qu'il a utilisé, ou **-1 quand les quinze sont occupés** : le son est *abandonné*, ce qu'un jeu
attend d'un effet (un bruit de pas manquant compte moins qu'un blocage). `playAtSpeed()` joue avec une autre hauteur pour cette seule
lecture ; une petite variation aléatoire (`0.7 + random.unit() * 0.8`) empêche les effets répétés de sonner mécaniquement.
Remarquez que la classe ne contient que la *description* du son, pas un canal : un canal n'appartient au son que pendant qu'il joue.
Déclarez vos sons une fois en portée fichier (`Sound blip(Blip, 1.0);`) et appelez `blip.play()` de n'importe où.

`sound.cpp` est un banc de test. A joue le bip, B joue la pièce à une hauteur aléatoire, X joue un balayage de 1,5 seconde (qui occupe son
canal assez longtemps pour qu'on le voie), et Y joue quinze balayages à la fois. Les seize carrés sont les canaux (gris arrêté, vert en lecture) :

```cpp
class SoundScene : public Scene {
public:
    Text t;
    int lastChannel;       // ce qu'a renvoyé le dernier play()
    int dropped;           // les lectures qui ont trouvé tous les canaux occupés

    SoundScene() : t(), lastChannel(-2), dropped(0) {}

    void note(int channel) {
        lastChannel = channel;
        if (channel < 0) dropped++;
    }

    void update() {
        Gamepad &pad = game->pad1;
        if (pad.pressed(BtnA)) note(blip.play());
        if (pad.pressed(BtnB)) note(coin.playAtSpeed(0.7 + game->random.unit() * 0.8));
        if (pad.pressed(BtnX)) note(sweep.play());
        if (pad.pressed(BtnY)) {
            for (int i = 0; i < 15; i++) note(sweep.play());
        }
    }

    void draw() {
        t.draw(20, 20, "A: BLIP   B: COIN (RANDOM PITCH)");
        t.draw(20, 44, "X: LONG SWEEP   Y: 15 SWEEPS");
        t.draw(20, 90, "CHANNELS (0 = MUSIC, 1..15 = EFFECTS)");
        for (int c = 0; c < 16; c++) {
            int state = get_channel_state(c);
            int color = color_darkgray;
            if (state == channel_playing) color = color_green;
            if (state == channel_paused)  color = color_yellow;
            fillRect(20 + c * 36, 120, 30, 30, color);
            t.number(24 + c * 36, 160, c);
        }
        t.draw(20, 220, "LAST PLAY RETURNED");  t.number(300, 220, lastChannel);
        t.draw(20, 246, "DROPPED (ALL BUSY)");  t.number(300, 246, dropped);
    }
};
```

![après Y : les quinze canaux d'effets jouent ; le X suivant n'en a trouvé aucun de libre et a été abandonné](images/ch12-sound.png)

Sur l'image, les 15 balayages remplissent les canaux 1 à 15 (le canal 0, celui de la musique, reste gris) ; un appui ultérieur sur X a renvoyé -1 et a été compté comme
abandonné. Quinze sons à la fois, c'est rare dans un vrai jeu ; il est utile de savoir ce qui se passe à la limite, et que la réponse est
« rien, en silence ».

> [!TIP]
> Donnez mentalement une priorité à chaque *sorte* de son. Si l'abandon d'un son avait de l'importance (un jingle de fin de partie), jouez-le sur un
> canal que vous lui avez réservé (`startOnChannel(14, ...)`) au lieu de la réserve, ou appliquez d'abord `stop_channel` au moins important.

## Musique et boucles

`Music` est un son en boucle sur le canal 0. Comme le SPU copie le drapeau de boucle du son au début d'une lecture, la classe le fixe
à chaque fois :

```cpp
class Music {
public:
    int id;
    int channel;
    float volume;

    Music(int soundId = -1, float vol = 1.0) : id(soundId), channel(MusicChannel), volume(vol) {}

    // Boucler entre deux positions d'échantillon (44100 échantillons = une seconde) au lieu du son entier.
    void setLoopPoints(int startSample, int endSample) {
        select_sound(id);
        set_sound_loop_start(startSample);
        set_sound_loop_end(endSample);
    }

    // Lance (ou relance) la piste depuis le début, en boucle.
    void play() { startOnChannel(channel, id, volume, 1.0, true); }

    void pause()  { pause_channel(channel); }
    void resume() { if (get_channel_state(channel) == channel_paused) play_channel(channel); }
    void stop()   { stop_channel(channel); }
    bool playing() { return get_channel_state(channel) == channel_playing; }

    void setVolume(float v) {
        volume = v;
        select_channel(channel);
        set_channel_volume(v);
    }
};
```

`pause()` et `stop()` sont différents : un canal en pause garde sa position et `resume()` reprend (jouer un canal *en pause* le fait
reprendre), un canal arrêté revient à la position 0. `setLoopPoints(start, end)` choisit la partie qui se répète, en échantillons (44 100 par seconde).
`theme.wav` dure trois secondes : une introduction de 0,5 seconde (22 050 échantillons) et un corps de 2,5 secondes. Avec les points de boucle 22 050 et 132 299,
l'introduction s'entend une fois et le corps se répète indéfiniment.

```cpp
enum ThemeFacts { ThemeLength = 132300, LoopStart = 22050, LoopEnd = 132299 };

Music theme(Theme, 0.7);
```

`music.cpp` montre la position du canal sous forme de barre, avec un repère au début de la boucle :

```cpp
    void draw() {
        t.draw(20, 20, "A: PLAY  B: PAUSE/RESUME  X: STOP");
        t.draw(20, 44, "UP/DOWN: VOLUME  Y: LOOP EVERYTHING");

        int state = get_channel_state(MusicChannel);
        t.draw(20, 100, "STATE");
        if (state == channel_playing) t.draw(100, 100, "PLAYING");
        else if (state == channel_paused) t.draw(100, 100, "PAUSED");
        else t.draw(100, 100, "STOPPED");

        int position = get_channel_position(MusicChannel);
        t.draw(20, 130, "POSITION");  t.number(130, 130, position);
        t.draw(20, 156, "VOLUME x100");  t.number(170, 156, volume * 100.0);

        // la barre : 600 pixels pour le son entier ; un repère là où commence la boucle
        fillRect(20, 220, 600, 20, color_darkgray);
        fillRect(20, 220, position * 600.0 / ThemeLength, 20, color_green);
        fillRect(20 + LoopStart * 600.0 / ThemeLength, 210, 2, 40, color_yellow);
        t.draw(20, 260, "YELLOW: LOOP START (22050)");
    }
};
```

La sortie ci-dessous est celle de l'ensemble de [`music.cpp`](examples/ch12-sound/music.cpp), reproduit ici en entier pour que rien n'en reste caché :

<details>
<summary>Le programme entier : <code>music.cpp</code></summary>

```cpp
// music.cpp : de la musique en boucle avec des points de boucle.  La piste a une introduction de 0,5 s et un corps de 2,5 s : elle
// joue l'introduction une fois, puis boucle sur le corps.  La barre montre la position du canal ; le repère
// est le début de la boucle.  A : jouer depuis le début, B : pause / reprise, X : arrêt,
// Haut / Bas : volume.  Y : boucler sur le son ENTIER à la place (introduction comprise).

#title "Ch 12: music"
#version 1.0
#sound Theme "assets/theme.wav"

#include "../lib/gamelib.hpp"

enum ThemeFacts { ThemeLength = 132300, LoopStart = 22050, LoopEnd = 132299 };

Music theme(Theme, 0.7);

class MusicScene : public Scene {
public:
    Text t;
    float volume;

    MusicScene() : t(), volume(0.7) {}

    void enter() { theme.setLoopPoints(LoopStart, LoopEnd); }

    void update() {
        Gamepad &pad = game->pad1;
        if (pad.pressed(BtnA)) theme.play();
        if (pad.pressed(BtnB)) {
            if (theme.playing()) theme.pause(); else theme.resume();
        }
        if (pad.pressed(BtnX)) theme.stop();
        if (pad.pressed(BtnY)) {
            theme.setLoopPoints(0, ThemeLength - 1);
            theme.play();
        }
        if (pad.repeated(BtnUp, 15, 4) && volume < 1.5)   { volume += 0.1; theme.setVolume(volume); }
        if (pad.repeated(BtnDown, 15, 4) && volume > 0.1) { volume -= 0.1; theme.setVolume(volume); }
    }

    void draw() {
        t.draw(20, 20, "A: PLAY  B: PAUSE/RESUME  X: STOP");
        t.draw(20, 44, "UP/DOWN: VOLUME  Y: LOOP EVERYTHING");

        int state = get_channel_state(MusicChannel);
        t.draw(20, 100, "STATE");
        if (state == channel_playing) t.draw(100, 100, "PLAYING");
        else if (state == channel_paused) t.draw(100, 100, "PAUSED");
        else t.draw(100, 100, "STOPPED");

        int position = get_channel_position(MusicChannel);
        t.draw(20, 130, "POSITION");  t.number(130, 130, position);
        t.draw(20, 156, "VOLUME x100");  t.number(170, 156, volume * 100.0);

        // la barre : 600 pixels pour le son entier ; un repère là où commence la boucle
        fillRect(20, 220, 600, 20, color_darkgray);
        fillRect(20, 220, position * 600.0 / ThemeLength, 20, color_green);
        fillRect(20 + LoopStart * 600.0 / ThemeLength, 210, 2, 40, color_yellow);
        t.draw(20, 260, "YELLOW: LOOP START (22050)");
    }
};

void main() {
    Game game;
    game.run(new MusicScene());
}
```

</details>

![la position à 36 750 échantillons (après l'introduction) et à 44 101 après le retour de la boucle](images/ch12-music.png)

À gauche : 50 trames après A (50 x 735 = 36 750 échantillons), la position est dans le corps. À droite : l'exécution continue au-delà de 132 300 échantillons, la position
est revenue au début de la boucle et la barre est à 44 101 : **la position ne revient jamais à 0**, l'introduction ne s'entend plus. Appuyer sur Y fixe
les points de boucle sur le son entier, et alors elle s'entend de nouveau.

Quelques remarques pratiques :

* **Où placer les points de boucle.** Choisissez-les là où la forme d'onde est silencieuse, ou sur une barre de mesure, sinon vous entendrez un clic. Les fichiers de test ici font s'éteindre chaque note
  jusqu'au silence, si bien que n'importe quelle frontière entre notes fonctionne.
* **Le volume.** `Music::setVolume` change immédiatement le volume du canal (les Haut/Bas de la démo le montrent : x100 70, 80...). Gardez la musique en dessous des effets :
  0,5 à 0,7 pour le thème et 1,0 pour les effets laisse les effets au premier plan.
* **Les scènes possèdent la musique.** Une scène lance sa piste dans `enter()` et l'arrête dans `leave()` ([chapitre 9](09-game-loop-and-scenes.fr.md#scènes)) : la démo de la
  bibliothèque fait cela, et la musique s'arrête d'elle-même quand le jeu revient au titre.
* **Le volume global** (`set_global_volume`, de 0 à 2) est la commande principale ; le `<v32/audio.hpp>` de v32cxx propose des enveloppes typées (`v32::set_master_volume`,
  `v32::Channel`) pour ceux qui les préfèrent.

## La musique sous forme de notes : V32SYNTH

Un enregistrement coûte 176 400 octets de cartouche par seconde, quel que soit son contenu. La plupart des musiques de jeu sont quelques instruments qui jouent
des notes, et une note, c'est une hauteur, une durée et un instrument. **V32SYNTH**, un petit synthétiseur de sons partagé par tous les langages des
outils v32, conserve la musique sous cette forme : un fichier texte `.tone` contient des instruments et des morceaux en MML (le langage de notes des anciens
ordinateurs), v32c++ le transforme en une table de notes en ROM plus un court son en boucle par forme d'onde, et un lecteur appelé
une fois par trame lance ces sons et module leur volume et leur vitesse sur les canaux 4 à 15 du SPU. Le SPU fait toujours le
mixage ; le synthétiseur ne fait que ce que fait `startOnChannel`, soixante fois par seconde.

[`examples/ch12-sound/synth/`](examples/ch12-sound/synth/) joue un même air de deux façons, sous forme de notes V32SYNTH et sous forme d'un
enregistrement réalisé à partir du même fichier ; A passe de l'un à l'autre, pour que vous puissiez entendre qu'ils concordent et comparer leurs coûts.

### Le fichier .tone

`tune.tone` (abrégé) contient des instruments, un morceau en boucle et deux effets :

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

Un instrument, c'est une forme d'onde (`sine`, `triangle`, `nestri`, `saw`, `square`, `pulse25`, `pulse12`, `noise`, `pnoise`),
un volume et une enveloppe (`adsr=1,8,0.6,8` : montée en 1 trame, descente en 8 jusqu'à 60 %, maintien, extinction en 8 après la note), avec
`vibrato`, `slide` et une hauteur fixe `pitch` pour les percussions. Dans une ligne de canal, `c d e f g a b` sont des notes, `8` une croche, `>` `<` une
octave vers le haut et vers le bas, `l8` la durée par défaut et `[ ... ]2` une répétition. Le format complet est décrit dans `docs/SYNTH.md` du projet
v32c++.

### #tone et les appels au synthétiseur

```cpp
#tone tunes "tune.tone"

class SynthScene : public Scene {
    void enter()  { synth_play(tunes_theme); }          // le morceau, sur les voix de musique
    void update() {
        Gamepad &pad = game->pad1;
        if (pad.pressed(BtnB)) synth_sfx(tunes_coin);    // un effet, par-dessus la musique
        synth_update();                                  // fait avancer chaque voix d'une trame
    }
    // ...
};
```

L'indication lit le fichier (une erreur indique son nom et la ligne), écrit les formes d'onde sous le nom `v32synth_<wave>.wav` à côté de lui et
ajoute un `#sound` pour chacune, met les notes dans une table en ROM, intègre le lecteur (`v32/synth.hpp`) et définit un nom pour
chaque morceau, effet et instrument : `tunes_theme`, `tunes_coin`, `tunes_lead`. Les appels sont de simples fonctions C, hors de
`namespace v32` : `synth_play`, `synth_sfx`, `synth_stop(cue)`, `synth_stop_music()`, `synth_playing(cue)`,
`synth_volume(0..15)`, `synth_note(voice, inst, note, frames, volume)`, et `synth_update()`, qui doit s'exécuter une fois par trame
(le `update()` de la scène est un bon endroit) ; sans lui, rien ne bouge après les premières notes.

Le synthétiseur possède les **canaux 4 à 15**. `Music` reste sur le canal 0. Le `Sound` de la bibliothèque prend le premier canal libre parmi
1 à 15, donc il utilise d'abord 1 à 3, mais quand ceux-ci sont occupés, il prend un canal inactif du synthétiseur, et la note suivante du synthétiseur
sur ce canal coupe l'effet. Dans un jeu qui utilise les deux, jouez les effets `Sound` à travers le synthétiseur ou limitez-les à trois à la fois.

### Le même air, enregistré

`MEDIAtoVIRCON`, qui convertit les images et les WAV pour la cartouche, joue aussi les fichiers `.tone`, et sa sortie est l'audio
même du synthétiseur, échantillon pour échantillon :

```sh
$ MEDIAtoVIRCON -o obj/tune.wav tune.tone          # le premier morceau, un passage : 13,72 s
$ MEDIAtoVIRCON -o tune.vsnd tune.tone             # ou directement en VSND
$ MEDIAtoVIRCON --song theme --loops 2 -o long.wav tune.tone
```

`synth.cpp` le charge avec `#sound Tune "obj/tune.wav"` et le joue avec `Music recording(Tune, 1.0)` : le son entier
boucle, et un passage d'un morceau en boucle se raccorde proprement à son propre début. Le `Makefile` du dossier produit `obj/tune.wav`, puis
exécute `v32c++` et `./Make.sh` (`make` ; sans `MEDIAtoVIRCON`, `make MEDIA_WAV='v32tone render tune.tone theme
obj/tune.wav'`).

### Ce que coûte chacun

Mesuré avec cet exemple (le CPU avec `v32sim --frame-stats`, par rapport au même programme avec le synthétiseur inactif) :

| | V32SYNTH | enregistré |
|---|---|---|
| le morceau | 3 000 octets de notes | 2 419 632 octets (13,72 s) |
| les formes d'onde | 21 600 octets (dont 16 400 pour `noise`) | aucune |
| la cartouche, avec l'un ou l'autre | environ 40 Ko | environ 2,43 Mo |
| CPU par trame | environ 1 400 cycles (0,6 % de 250 000) | aucun : le SPU le joue |
| changer le tempo, les instruments | modifier le `.tone` | l'enregistrer de nouveau |
| le son possible | chiptune : neuf formes d'onde | n'importe quoi |

L'air synthétisé est environ **60 fois plus petit**, et un morceau plus long n'ajoute que ses notes. Son prix, c'est un peu de CPU et le
son lui-même : des ondes carrées et du bruit, pas un orchestre. Un jeu peut avoir les deux : des enregistrements pour une voix ou un jingle sur les
canaux 0 à 3, et le synthétiseur pour le reste.

### MIDI

```sh
$ MEDIAtoVIRCON song.mid                           # song.tone (morceau « main »), à côté de song.mid
$ MEDIAtoVIRCON --grid 32 --voices 6 song.mid      # grille plus fine, au plus 6 canaux
```

Un fichier MIDI standard devient un `.tone` que vous pouvez modifier : les notes sont arrondies à la grille, les accords répartis sur les canaux, et un
instrument de départ est choisi d'après le programme General MIDI de chaque note (le canal de batterie devient grosse caisse, caisse claire, charleston et tom).

## Assembler le tout

| | Classe | Canal ou canaux | Usage typique |
|---|---|---|---|
| Effet | `Sound` | le premier libre parmi 1..15 | `blip.play()` |
| Effet à hauteur variable | `Sound` | le premier libre parmi 1..15 | `coin.playAtSpeed(0.7 + random.unit() * 0.8)` |
| Musique | `Music` | 0 | `theme.play()` dans `enter()`, `theme.stop()` dans `leave()` |
| Effet réservé | `startOnChannel` | à votre choix | un jingle qui ne doit jamais être abandonné |
| Musique sous forme de notes | V32SYNTH (`#tone`) | 4..15 | `synth_play(tunes_theme)`, `synth_update()` à chaque trame |

Vous avez maintenant toutes les pièces : une boucle et des scènes ([chapitre 9](09-game-loop-and-scenes.fr.md)), des sprites et du texte ([chapitre 10](10-graphics.fr.md)), les entrées
([chapitre 11](11-input.fr.md)) et le son. Les trois chapitres suivants s'en servent pour construire [Pong](13-tutorial-pong.fr.md), [Snake](14-tutorial-snake.fr.md) et [un scroller](15-tutorial-scroller.fr.md).

---

← [11. Entrées](11-input.fr.md) · [Index](README.fr.md) · [13. Tutoriel : Pong](13-tutorial-pong.fr.md) →
