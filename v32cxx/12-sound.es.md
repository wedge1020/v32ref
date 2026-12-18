[English](12-sound.md) | **Español** | [Français](12-sound.fr.md)

# 12. Sonido

El chip de sonido de Vircon32 (la SPU) tiene un modelo sencillo: los **sonidos** son datos del cartucho, los **canales** los reproducen,
y hay 16 canales. Todo lo que hace un juego con el sonido es elegir un canal, darle un sonido, un volumen y una
velocidad, y decirle que reproduzca. Este capítulo explica ese modelo, construye después el **`Sound`** de la biblioteca (un efecto sobre un pool
compartido de canales) y **`Music`** (una pista en bucle en un canal propio), y mide lo que hace realmente una reproducción en el chip.

Necesitas el [capítulo 9](09-game-loop-and-scenes.es.md) (escenas) y el [capítulo 11](11-input.es.md) (los botones que disparan los sonidos). La
SPU al completo está en el [capítulo 10 de v32as](../v32as/10-sound.es.md) y en la [referencia de ensamblador](../asmref.es.md#spu). Los programas están en
[`examples/ch12-sound/`](examples/ch12-sound/), con los cuatro sonidos creados por `make_assets.py`. Compila cada uno con
`v32c++ -o obj/NAME.c NAME.cpp && ./Make.sh`.

## Contenido

- [El modelo de la SPU](#el-modelo-de-la-spu)
- [Una clase de sonido](#una-clase-de-sonido)
- [Música y bucles](#música-y-bucles)
- [Música como notas: V32SYNTH](#música-como-notas-v32synth)
- [Juntándolo todo](#juntándolo-todo)

## El modelo de la SPU

Tres ideas.

Los **sonidos** son recursos. Nombras un archivo WAV con una indicación `#sound` (`#sound Blip "assets/blip.wav"`) y el script de
compilación ejecuta el `wav2vircon` oficial, que acepta **PCM de 16 bits, 44.100 Hz**, mono o estéreo (un sonido en otro formato pasa por el conversor de la comunidad [MEDIAtoVIRCON](04-the-build-pipeline.es.md#otros-formatos-multimedia-mediatovircon)). Igual que con las texturas, el nombre se convierte en un
`#define` con el número del sonido (0, 1, 2... por orden). Un cartucho admite hasta 1.024 sonidos; el sonido -1 es el de la BIOS.

Los **canales** reproducen sonidos. Hay 16 (numerados del 0 al 15); cada uno está *parado*, *reproduciendo* o *en pausa*, y tiene un sonido asignado, un
**volumen** (de 0 a 8, por defecto 0,5), una **velocidad** (1.0 = tono normal; 2.0 suena una octava más alto y el doble de rápido; la velocidad cambia
también la duración, porque es la reproducción de las mismas muestras), una posición en muestras y un indicador de bucle. Reproducir un sonido consiste en:
asignarlo a un canal (**solo es posible mientras el canal está parado**), fijar volumen y velocidad, reproducir. El volumen final es el volumen del canal por el
volumen global (de 0 a 2).

El **bucle** es una propiedad del *sonido*, que se copia al canal cuando empieza a reproducir: un sonido tiene un indicador de bucle y dos **puntos
de bucle** (posiciones de muestra, incluidas). Un bucle más corto que el sonido te permite reproducir una introducción una vez y después repetir un cuerpo.

Dos hechos más dan forma al código:

* Las órdenes no se oyen al instante. La SPU produce el audio de un fotograma al **principio** del fotograma, a partir del estado en que la
  dejaste, así que un sonido que arrancas en el fotograma N se oye desde el fotograma N+1. A 735 muestras por fotograma esto es imperceptible.
* Muchas funciones del SDK trabajan sobre **"el canal seleccionado"** (`set_channel_volume`, `set_channel_speed`, ...) y algunas de las
  demás seleccionan un canal como efecto secundario (`get_channel_state(c)`, `play_channel(c)`). La selección es estado global, así que una
  biblioteca nunca debería depender de ella. Las funciones basadas en el SDK de `sound.hpp` siempre seleccionan lo que necesitan justo antes de usarlo.

### Lo que escribe realmente una reproducción

`sound.cpp` reproduce un pitido con una pulsación de A. La traza de la SPU de v32sim (`--spu-trace=FILE`, y después `--trace-dump=FILE`) lista todas las
escrituras en los puertos de la SPU en el fotograma:

La salida de abajo es la salida de todo [`sound.cpp`](examples/ch12-sound/sound.cpp), que se lista aquí completo para que no quede nada sin ver:

<details>
<summary>El programa completo: <code>sound.cpp</code></summary>

```cpp
// sound.cpp: efectos de sonido sobre el pool compartido de canales.  A: pitido, B: moneda con un tono aleatorio,
// X: un barrido largo (mantiene ocupado su canal), Y: quince pitidos a la vez.  Los dieciséis canales
// se dibujan como cuadrados: gris parado, verde reproduciendo, amarillo en pausa.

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
    int lastChannel;       // lo que devolvió el último play()
    int dropped;           // reproducciones que encontraron todos los canales ocupados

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
W 0x300 SPU_Command = 0x00000032 (50)            parar el canal (no hace nada si ya está parado)
W 0x303 SPU_SelectedChannel = 0x00000001 (1)
W 0x309 SPU_ChannelAssignedSound = 0x00000000 (0)  dar al canal 1 el sonido 0
W 0x303 SPU_SelectedChannel = 0x00000001 (1)
W 0x30A SPU_ChannelVolume = 0x3F800000 (1065353216)  1.0 como los bits de un float
W 0x30B SPU_ChannelSpeed = 0x3F800000 (1065353216)   1.0
W 0x302 SPU_SelectedSound = 0x00000000 (0)
W 0x305 SPU_SoundPlayWithLoop = 0x00000000 (0)       sin bucle
W 0x303 SPU_SelectedChannel = 0x00000001 (1)
W 0x300 SPU_Command = 0x00000030 (48)            reproducir el canal seleccionado
```

Nada más: un efecto de sonido son diez escrituras de puerto. (Después de ellas la traza muestra 16 escrituras de `SPU_SelectedChannel` en cada fotograma:
es el propio indicador de canales de la demo, que llama a `get_channel_state(c)` para cada canal para colorear un cuadrado.)

## Una clase de sonido

Dos piezas pequeñas. Primero, el asignador de canales: la biblioteca reparte los canales por función. **El canal 0 es la música**, **los canales del 1 al
15 son un pool compartido por todos los efectos**, y un efecto nuevo toma el primer canal que esté parado:

```cpp
enum SoundLayout {
    MusicChannel = 0,
    FirstEffectChannel = 1,
    LastEffectChannel = 15
};

// El primer canal parado en first..last, o -1 cuando todos están ocupados.
int findFreeChannel(int first, int last) {
    for (int c = first; c <= last; c++) {
        if (get_channel_state(c) == channel_stopped) return c;
    }
    return -1;
}

// Arranca el sonido "id" en el canal c, desde el principio, con el volumen, la velocidad y el bucle dados.
// (El bucle es una propiedad del SONIDO que el canal copia cuando empieza a reproducir.)
void startOnChannel(int c, int id, float volume, float speed, bool loop) {
    stop_channel(c);                 // el sonido de un canal solo puede cambiar mientras está parado
    assign_channel_sound(c, id);
    select_channel(c);
    set_channel_volume(volume);
    set_channel_speed(speed);
    select_sound(id);
    set_sound_loop(loop);
    play_channel(c);
}
```

`startOnChannel` es la secuencia de la traza: parar (para que se permita la asignación), asignar, seleccionar, volumen y velocidad,
seleccionar el sonido, fijar su indicador de bucle, reproducir. Todo son llamadas normales al SDK; la clase no oculta la SPU, pone nombre a los pasos.

Un **`Sound`** es entonces un valor diminuto: un id, un volumen y una velocidad.

```cpp
class Sound {
public:
    int id;            // el número que dio una indicación "#sound"
    float volume;      // de 0 a 8, 1.0 = como se grabó
    float speed;       // 1.0 = tono normal, 2.0 = una octava más alto (y el doble de rápido)

    Sound(int soundId = -1, float vol = 1.0) : id(soundId), volume(vol), speed(1.0) {}

    // Reproduce en el primer canal de efectos libre y lo devuelve, o -1 cuando todos los canales están ocupados
    // (entonces el sonido se descarta, que es lo que un juego quiere de un efecto).
    int play() const { return playAtSpeed(speed); }

    // Lo mismo con otro tono para esta reproducción (una pequeña variación hace que las repeticiones suenen vivas).
    int playAtSpeed(float s) const {
        int c = findFreeChannel(FirstEffectChannel, LastEffectChannel);
        if (c < 0) return -1;
        startOnChannel(c, id, volume, s, false);
        return c;
    }
};
```

`play()` devuelve el canal que usó, o **-1 cuando los quince están ocupados**: el sonido se *descarta*, que es lo que un juego
quiere de un efecto (un paso que falta importa menos que un parón). `playAtSpeed()` reproduce con otro tono para esa
reproducción; una pequeña variación aleatoria (`0.7 + random.unit() * 0.8`) evita que los efectos repetidos suenen mecánicos.
Fíjate en que la clase guarda solo la *descripción* del sonido, no un canal: un canal pertenece al sonido solo mientras se está reproduciendo.
Declara tus sonidos una vez en el ámbito de archivo (`Sound blip(Blip, 1.0);`) y llama a `blip.play()` desde donde quieras.

`sound.cpp` es un banco de pruebas. A reproduce el pitido, B reproduce la moneda con un tono aleatorio, X reproduce un barrido de 1,5 segundos (que ocupa su
canal lo bastante como para verlo), e Y reproduce quince barridos a la vez. Los dieciséis cuadrados son los canales (gris parado, verde reproduciendo):

```cpp
class SoundScene : public Scene {
public:
    Text t;
    int lastChannel;       // lo que devolvió el último play()
    int dropped;           // reproducciones que encontraron todos los canales ocupados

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

![tras Y: los quince canales de efectos reproducen; la siguiente X no encontró ninguno libre y se descartó](images/ch12-sound.png)

En la imagen, los 15 barridos llenan los canales del 1 al 15 (el canal 0, el de la música, sigue gris); una pulsación posterior de X devolvió -1 y se contó como
descartada. Quince sonidos a la vez es raro en un juego real; es útil saber qué pasa en el límite, y que la respuesta es
"no pasa nada, en silencio".

> [!TIP]
> Da a cada *tipo* de sonido una prioridad en tu cabeza. Si descartar un sonido importara (la sintonía de fin de partida), reprodúcelo en un
> canal que hayas reservado para él (`startOnChannel(14, ...)`) en lugar del pool, o haz primero `stop_channel` del menos importante.

## Música y bucles

`Music` es un sonido en bucle en el canal 0. Como la SPU copia el indicador de bucle del sonido al empezar una reproducción, la clase lo fija
cada vez:

```cpp
class Music {
public:
    int id;
    int channel;
    float volume;

    Music(int soundId = -1, float vol = 1.0) : id(soundId), channel(MusicChannel), volume(vol) {}

    // Bucle entre dos posiciones de muestra (44100 muestras = un segundo) en lugar del sonido entero.
    void setLoopPoints(int startSample, int endSample) {
        select_sound(id);
        set_sound_loop_start(startSample);
        set_sound_loop_end(endSample);
    }

    // Arranca (o vuelve a arrancar) la pista desde el principio, en bucle.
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

`pause()` y `stop()` son distintos: un canal en pausa conserva su posición y `resume()` continúa (reproducir un canal *en pausa* lo
reanuda), y un canal parado vuelve a la posición 0. `setLoopPoints(start, end)` elige la parte que se repite, en muestras (44.100 por segundo).
`theme.wav` dura tres segundos: una introducción de 0,5 segundos (22.050 muestras) y un cuerpo de 2,5 segundos. Con los puntos de bucle 22.050 y 132.299, la
introducción se oye una vez y el cuerpo se repite indefinidamente.

```cpp
enum ThemeFacts { ThemeLength = 132300, LoopStart = 22050, LoopEnd = 132299 };

Music theme(Theme, 0.7);
```

`music.cpp` muestra la posición del canal como una barra con una marca en el inicio del bucle:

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

        // la barra: 600 píxeles para el sonido entero; una marca donde empieza el bucle
        fillRect(20, 220, 600, 20, color_darkgray);
        fillRect(20, 220, position * 600.0 / ThemeLength, 20, color_green);
        fillRect(20 + LoopStart * 600.0 / ThemeLength, 210, 2, 40, color_yellow);
        t.draw(20, 260, "YELLOW: LOOP START (22050)");
    }
};
```

La salida de abajo es la salida de todo [`music.cpp`](examples/ch12-sound/music.cpp), que se lista aquí completo para que no quede nada sin ver:

<details>
<summary>El programa completo: <code>music.cpp</code></summary>

```cpp
// music.cpp: música en bucle con puntos de bucle.  La pista tiene una introducción de 0,5 s y un cuerpo de 2,5 s:
// reproduce la introducción una vez y después repite el cuerpo.  La barra muestra la posición del canal; la marca
// es el inicio del bucle.  A: reproducir desde el principio, B: pausa / reanudar, X: parar,
// Arriba / Abajo: volumen.  Y: repetir en bucle el sonido ENTERO (introducción incluida).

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

        // la barra: 600 píxeles para el sonido entero; una marca donde empieza el bucle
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

![la posición a 36.750 muestras (pasada la introducción) y a 44.101 tras dar la vuelta el bucle](images/ch12-music.png)

Izquierda: 50 fotogramas después de A (50 x 735 = 36.750 muestras) la posición está dentro del cuerpo. Derecha: la ejecución continúa más allá de las 132.300 muestras, la posición
ha vuelto al inicio del bucle y la barra está en 44.101: **la posición nunca vuelve a 0**, la introducción no se vuelve a oír. Pulsar Y pone
los puntos de bucle en el sonido entero, y entonces sí se oye.

Algunas notas prácticas:

* **Dónde van los puntos de bucle.** Elígelos donde la forma de onda esté en silencio, o en una línea divisoria de compás, o oirás un chasquido. Los archivos de prueba de aquí apagan cada nota
  hasta el silencio, así que cualquier frontera entre notas sirve.
* **Volumen.** `Music::setVolume` cambia el volumen del canal inmediatamente (el Arriba/Abajo de la demo lo muestra: x100 70, 80...). Mantén la música por debajo de los efectos:
  de 0,5 a 0,7 para el tema y 1.0 para los efectos deja los efectos por encima.
* **Las escenas son dueñas de la música.** Una escena arranca su pista en `enter()` y la para en `leave()` ([capítulo 9](09-game-loop-and-scenes.es.md#escenas)): la demo de la
  biblioteca lo hace así, y la música se para sola cuando el juego vuelve al título.
* **El volumen global** (`set_global_volume`, de 0 a 2) es el control maestro; el `<v32/audio.hpp>` de v32cxx tiene envoltorios tipados (`v32::set_master_volume`,
  `v32::Channel`) para quien los prefiera.

## Música como notas: V32SYNTH

Una grabación cuesta 176.400 bytes de cartucho por segundo, contenga lo que contenga. La mayor parte de la música de un juego son unos pocos instrumentos tocando
notas, y una nota es un tono, una duración y un instrumento. **V32SYNTH**, un pequeño sintetizador de tonos que comparten todos los lenguajes de las
herramientas v32, guarda la música de esa forma: un archivo de texto `.tone` contiene instrumentos y canciones en MML (el lenguaje de notas de los viejos
ordenadores), v32c++ lo convierte en una tabla de notas en ROM más un sonido corto en bucle por cada forma de onda, y un reproductor al que se llama
una vez por fotograma arranca esos sonidos y modula su volumen y su velocidad en los canales 4 a 15 de la SPU. La SPU sigue haciendo la
mezcla; el sintetizador solo hace lo que hace `startOnChannel`, sesenta veces por segundo.

[`examples/ch12-sound/synth/`](examples/ch12-sound/synth/) toca una misma melodía de dos maneras, como notas de V32SYNTH y como una
grabación hecha a partir del mismo archivo; A cambia entre ambas, para que puedas oír que coinciden y comparar los costes.

### El archivo .tone

`tune.tone` (acortado) tiene instrumentos, una canción en bucle y dos efectos:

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

Un instrumento es una forma de onda (`sine`, `triangle`, `nestri`, `saw`, `square`, `pulse25`, `pulse12`, `noise`, `pnoise`),
un volumen y una envolvente (`adsr=1,8,0.6,8`: sube en 1 fotograma, baja en 8 hasta el 60 %, se mantiene, se apaga en 8 tras la nota), con
`vibrato`, `slide` y un `pitch` fijo para la percusión. En una línea de canal, `c d e f g a b` son notas, `8` una corchea, `>` `<` subir y bajar una
octava, `l8` la duración por defecto y `[ ... ]2` una repetición. El formato completo está en `docs/SYNTH.md` del proyecto
v32c++.

### #tone y las llamadas al sintetizador

```cpp
#tone tunes "tune.tone"

class SynthScene : public Scene {
    void enter()  { synth_play(tunes_theme); }          // la canción, en las voces de música
    void update() {
        Gamepad &pad = game->pad1;
        if (pad.pressed(BtnB)) synth_sfx(tunes_coin);    // un efecto, por encima de la música
        synth_update();                                  // avanza todas las voces un fotograma
    }
    // ...
};
```

La indicación lee el archivo (un error indica el archivo y la línea), escribe las formas de onda como `v32synth_<wave>.wav` a su lado y
añade un `#sound` para cada una, pone las notas en una tabla en ROM, incorpora el reproductor (`v32/synth.hpp`) y define un nombre para
cada canción, efecto e instrumento: `tunes_theme`, `tunes_coin`, `tunes_lead`. Las llamadas son funciones normales de C, fuera de
`namespace v32`: `synth_play`, `synth_sfx`, `synth_stop(cue)`, `synth_stop_music()`, `synth_playing(cue)`,
`synth_volume(0..15)`, `synth_note(voice, inst, note, frames, volume)` y `synth_update()`, que tiene que ejecutarse una vez por fotograma
(el `update()` de la escena es un buen sitio); sin ella nada avanza después de las primeras notas.

El sintetizador es dueño de **los canales 4 a 15**. `Music` se queda en el canal 0. El `Sound` de la biblioteca toma el primer canal libre del
1 al 15, así que usa primero del 1 al 3, pero cuando están ocupados toma un canal inactivo del sintetizador, y la siguiente nota del sintetizador
en él corta el efecto. En un juego que use ambos, reproduce los efectos de `Sound` a través del sintetizador o limítalos a tres a la vez.

### La misma melodía, grabada

`MEDIAtoVIRCON`, que convierte imágenes y WAV para el cartucho, también reproduce archivos `.tone`, y su salida es el
propio audio del sintetizador, muestra a muestra:

```sh
$ MEDIAtoVIRCON -o obj/tune.wav tune.tone          # la primera canción, una pasada: 13,72 s
$ MEDIAtoVIRCON -o tune.vsnd tune.tone             # o directamente a VSND
$ MEDIAtoVIRCON --song theme --loops 2 -o long.wav tune.tone
```

`synth.cpp` la carga con `#sound Tune "obj/tune.wav"` y la reproduce con `Music recording(Tune, 1.0)`: el sonido entero
se repite en bucle, y una pasada de una canción en bucle empalma limpiamente con su propio principio. El `Makefile` de la carpeta crea `obj/tune.wav` y después
ejecuta `v32c++` y `./Make.sh` (`make`; sin `MEDIAtoVIRCON`, `make MEDIA_WAV='v32tone render tune.tone theme
obj/tune.wav'`).

### Lo que cuesta cada uno

Medido con este ejemplo (la CPU con `v32sim --frame-stats`, frente al mismo programa con el sintetizador inactivo):

| | V32SYNTH | grabada |
|---|---|---|
| la canción | 3.000 bytes de notas | 2.419.632 bytes (13,72 s) |
| las formas de onda | 21.600 bytes (16.400 de ellos de `noise`) | ninguna |
| el cartucho, con una u otra | unos 40 KB | unos 2,43 MB |
| CPU por fotograma | unos 1.400 ciclos (el 0,6 % de 250.000) | ninguna: la reproduce la SPU |
| cambiar el tempo, los instrumentos | editar el `.tone` | volver a grabarla |
| cómo puede sonar | chiptune: nueve formas de onda | como quieras |

La melodía del sintetizador es unas **60 veces más pequeña**, y una canción más larga solo añade sus notas. Su precio es un poco de CPU y el
propio sonido: ondas cuadradas y ruido, no una orquesta. Un juego puede tener ambos, grabaciones para una voz o una sintonía en los
canales 0 a 3 y el sintetizador para el resto.

### MIDI

```sh
$ MEDIAtoVIRCON song.mid                           # song.tone (canción "main"), junto a song.mid
$ MEDIAtoVIRCON --grid 32 --voices 6 song.mid      # cuadrícula más fina, como mucho 6 canales
```

Un Standard MIDI File se convierte en un `.tone` que puedes editar: notas redondeadas a la cuadrícula, acordes repartidos entre canales, un
instrumento inicial a partir del programa General MIDI de cada nota (el canal de percusión se convierte en bombo, caja, charles y tom).

## Juntándolo todo

| | Clase | Canal(es) | Uso típico |
|---|---|---|---|
| Efecto | `Sound` | el primero libre de 1..15 | `blip.play()` |
| Efecto con tono variado | `Sound` | el primero libre de 1..15 | `coin.playAtSpeed(0.7 + random.unit() * 0.8)` |
| Música | `Music` | 0 | `theme.play()` en `enter()`, `theme.stop()` en `leave()` |
| Efecto reservado | `startOnChannel` | el que elijas | una sintonía que nunca debe descartarse |
| Música como notas | V32SYNTH (`#tone`) | 4..15 | `synth_play(tunes_theme)`, `synth_update()` en cada fotograma |

Ya tienes todas las piezas: un bucle y escenas ([capítulo 9](09-game-loop-and-scenes.es.md)), sprites y texto ([capítulo 10](10-graphics.es.md)), entrada
([capítulo 11](11-input.es.md)) y sonido. Los tres capítulos siguientes las usan para construir [Pong](13-tutorial-pong.es.md), [Snake](14-tutorial-snake.es.md) y [un scroller](15-tutorial-scroller.es.md).

---

← [11. Entrada](11-input.es.md) · [Índice](README.es.md) · [13. Tutorial: Pong](13-tutorial-pong.es.md) →
