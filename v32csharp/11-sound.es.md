[English](11-sound.md) | **Español** | [Français](11-sound.fr.md)

# 11. Sonido

El chip de sonido de la consola reproduce sonidos grabados en el cartucho, en 16 canales a la vez. La música y los efectos suelen ser archivos WAV. La otra forma es música escrita como notas y tocada por V32SYNTH, que ocupa una pequeña parte del espacio del cartucho. Este capítulo muestra las dos, con los ejemplos de [examples/ch11-sound/](examples/ch11-sound/).

![Una línea de controles, el volumen de la música y dieciséis casillas numeradas del 0 al 15, con las casillas 14 y 15 encendidas](images/ch11-sound.png)

## Contenido

- [Archivos de sonido](#archivos-de-sonido)
- [Reproducir un sonido](#reproducir-un-sonido)
- [Canales](#canales)
- [Música](#música)
- [Pausa, volumen y fundido](#pausa-volumen-y-fundido)
- [El volumen y la velocidad se quedan en el canal](#el-volumen-y-la-velocidad-se-quedan-en-el-canal)
- [Música como notas: tone y Synth](#música-como-notas-tone-y-synth)
- [Comprobar el sonido sin escuchar](#comprobar-el-sonido-sin-escuchar)

## Archivos de sonido

```csharp
#sound Theme "assets/theme.wav"
#sound Shoot "assets/shoot.wav"
#sound Boom "assets/boom.wav"
```

`#sound Name "file.wav"` mete un sonido en el cartucho, y `Name` es su número, un `int`: 0, 1, 2 en el orden de las líneas. El WAV debe ser de 16 bits a 44100 muestras por segundo, mono o estéreo; la construcción lo convierte con `wav2vircon`. La consola guarda todos los sonidos en estéreo de 16 bits, 176 400 bytes por segundo, así que haz grabaciones cortas.

## Reproducir un sonido

Las llamadas están en la clase `Audio`:

| Llamada | Hace |
|---|---|
| `PlaySound(sound)` | reproduce en el primer canal parado y devuelve su número, o -1 si todos están ocupados |
| `PlaySoundInChannel(sound, channel)` | reproduce en ese canal, desde el principio del sonido |
| `StopChannel(channel)`, `StopAll()` | detiene un canal, o todos |
| `PauseChannel(channel)`, `ResumeChannel(channel)` | deja un canal donde está, y sigue |
| `IsPlaying(channel)` | verdadero mientras el canal suena |
| `SelectChannel(channel)` | elige el canal para las dos llamadas siguientes |
| `SetChannelVolume(v)` | 0 silencio, 1 como se grabó, 2 el doble de fuerte |
| `SetChannelSpeed(s)` | 2 es el doble de rápido y una octava más agudo, 0.5 una octava más grave |
| `SetGlobalVolume(v)` | el volumen de todo |
| `SelectSound(sound)`, `SetSoundLoop(true)` | hacen que un sonido se repita en bucle |

Todas vuelven enseguida: el sonido suena mientras el juego continúa.

## Canales

Un canal reproduce un sonido cada vez. Cuál usar depende del sonido:

- **Cualquier canal libre** (`PlaySound`) para efectos cortos que puedan solaparse, como los disparos: dos seguidos suenan en dos canales, ambos hasta el final.
- **Un canal propio** (`PlaySoundInChannel`) para un efecto que deba reiniciarse en vez de acumularse, y para la música, que nada más debe interrumpir.

[sound.cs](examples/ch11-sound/sound.cs) hace las dos cosas, y cambia un poco la velocidad de cada disparo para que veinte no suenen como uno repetido:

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

## Música

La música es un sonido en bucle, en un canal reservado para ella. Repetirse es una propiedad del **sonido**, que el canal toma al empezar, así que fíjala antes de reproducir:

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

`PlaySound` toma el primer canal parado contando desde 0, así que la música en el canal 15 no le estorba. Un bucle vuelve a empezar desde la primera muestra: corta el archivo de música para que su final enlace con su principio.

## Pausa, volumen y fundido

Una pantalla de pausa pausa la música en vez de detenerla, para que siga desde la misma nota. El programa recuerda en cuál de los dos estados está, ya que `IsPlaying` es falso para un canal en pausa:

```csharp
if (Gamepad.IsPressed(Button.X))
{
    s_paused = !s_paused;
    if (s_paused) Audio.PauseChannel(MusicChannel);
    else Audio.ResumeChannel(MusicChannel);
}
```

El volumen se fija en el canal seleccionado:

```csharp
static void SetMusicVolume()
{
    Audio.SelectChannel(MusicChannel);
    Audio.SetChannelVolume(s_volume);
}
```

Un fundido de salida lo baja un poco cada fotograma y al final detiene el canal:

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

## El volumen y la velocidad se quedan en el canal

Un canal conserva su volumen y su velocidad cuando su sonido termina y cuando empieza el siguiente. Después de un efecto reproducido a media velocidad para un golpe grave, el siguiente sonido que caiga en ese canal irá también a media velocidad. Con `PlaySound`, que elige el canal por ti, fija ambos cada vez, como hace `Effect`; o da a cada efecto especial su propio canal.

Mantén los efectos por debajo de 1 para que varios a la vez no distorsionen, y la música más baja todavía.

## Música como notas: tone y Synth

**V32SYNTH** es un pequeño sintetizador que comparten las herramientas v32. Escribes la música en un archivo de texto, un archivo `.tone`, y lo nombras en el programa:

```csharp
#tone Music "tune.tone"
```

v32csharp convierte el archivo en una tabla de notas en el cartucho y un sonido corto en bucle por cada forma de onda (los escribe como `v32synth_<wave>.wav` junto al archivo `.tone` y los añade él mismo al cartucho; no hace falta ningún Makefile). Cada instrumento, canción y efecto del archivo pasa a ser un miembro de `Music`. Esto es parte de [tune.tone](examples/ch11-sound/tune.tone):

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

Un **instrumento** es una forma de onda, un volumen y una envolvente (`adsr`: ataque, caída, nivel de sostenimiento, relajación). Una **canción** (`song`) tiene hasta ocho líneas de canal que suenan juntas: `c d e f g a b` son notas, un número detrás es su duración (`8` una corchea), `o5` fija la octava, `>` y `<` suben y bajan una, `[ ... ]2` repite. Un **sfx** es una canción corta que suena por encima de la música.

[synth.cs](examples/ch11-sound/synth.cs) lo maneja con la clase `Synth`:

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

| Llamada | Hace |
|---|---|
| `Play(song)`, `StopMusic()`, `IsMusicPlaying()` | la música; una canción `loop` se repite hasta que se detiene |
| `Sfx(effect)` | un efecto por encima de la música; pueden solaparse varios |
| `Stop(cue)`, `IsPlaying(cue)` | una canción o un efecto |
| `Note(voice, instrument, note, frames, volume)` | una nota en la voz 1 a 12; `note` es un número MIDI (60 es el do central), volumen de 0 a 15 |
| `Volume(level)`, `VolumeMusic(level)`, `VolumeSfx(level)` | todo, las voces de música (1 a 8), las de efectos (9 a 12); de 0 a 15 |
| `VolumeVoice(voice, level)` | una voz; 0 la silencia mientras su parte sigue |

El sintetizador avanza un fotograma en cada `Time.EndFrame()` (o `Time.Wait`), así que un bucle que no lo llame deja la música quieta.

Usa los **canales 4 a 15**. Reproduce tus propios archivos WAV en los canales 0 a 3, para que las notas del sintetizador y tus sonidos no se corten entre sí: `PlaySound` toma el primer canal parado, que es uno de esos mientras no se solapen más de cuatro sonidos tuyos.

En el cartucho, la canción del ejemplo son unos pocos miles de bytes de notas y seis formas de onda diminutas, y el cartucho entero ocupa unos 75 KB. Los mismos 13,7 segundos grabados en un WAV serían 2,4 MB. El precio es un poco de tiempo de CPU en cada fotograma, y el sonido de las ondas cuadradas, triangulares y el ruido. Una grabación puede sonar como cualquier cosa.

## Comprobar el sonido sin escuchar

`v32sim --audio=FILE` escribe en un archivo WAV todo lo que el programa reproduce, así que una ejecución con guion se puede comprobar en un editor de sonido o con un script:

```sh
v32sim -r -q --fast --max-frames=900 \
    --input='A@120-121,A@125-126,B@200-201,X@300-301,X@420-421,L@480-481,L@490-491,L@500-501,Y@600-601,START@800-801' \
    --audio=sound.wav bin/sound.v32
```

En esa ejecución la música empieza enseguida, los dos disparos y la explosión se suman a ella, hay silencio mientras está en pausa del fotograma 300 al 420, su nivel baja a la mitad tras tres pulsaciones de L, se funde hasta desaparecer en aproximadamente medio segundo después de Y, y START la recupera.

---

← [10. Entrada](10-input.es.md) · [Índice](README.es.md) · [12. Tutorial: Pong](12-tutorial-pong.es.md) →
