[English](09-sound.md) | **Español** | [Français](09-sound.fr.md)

# 9. Sonido

Vircon32 reproduce audio muestreado: le das grabaciones (archivos WAV), y un chip de sonido, la
**SPU**, mezcla hasta 16 a la vez, cada una en su propio canal, con su propio volumen y velocidad
de reproducción. No hay sintetizador ni *tracker*; la música no es más que una grabación larga,
normalmente en bucle. v32lua envuelve el chip en dos pequeños espacios de nombres, `music.*` y
`sfx.*`, y además expone los puertos en bruto para cuando necesitas control total.

Este capítulo trata el modelo de la SPU, cómo preparar y registrar sonidos, la API `music`/`sfx` y
sus convenciones de canales, los bucles y los puntos de bucle, el volumen y el tono, la interfaz de
puertos en bruto, incluidas las reglas de orden de escritura que hacen fácil equivocarse, y
V32SYNTH, un pequeño sintetizador de tonos por software que toca música escrita como notas por una
fracción del espacio de cartucho que ocupa una grabación.

Este documento describe v32lua `20270101-release`.

## Contenido

- [El modelo de la SPU](#el-modelo-de-la-spu)
- [Registrar sonidos: --#sound](#registrar-sonidos---sound)
- [Preparar archivos WAV](#preparar-archivos-wav)
- [music.* y sfx.*](#music-y-sfx)
- [Los canales y a quién pertenecen](#los-canales-y-a-quién-pertenecen)
- [Bucles y puntos de bucle](#bucles-y-puntos-de-bucle)
- [Volumen y velocidad](#volumen-y-velocidad)
- [Pausa, parada y estado de reproducción](#pausa-parada-y-estado-de-reproducción)
- [Los puertos de la SPU en bruto](#los-puertos-de-la-spu-en-bruto)
- [La biblioteca auxiliar de audio](#la-biblioteca-auxiliar-de-audio)
- [Música con V32SYNTH](#música-con-v32synth)
- [Juntándolo todo](#juntándolo-todo)

## El modelo de la SPU

(Detalles del hardware: [SPU](../asmref.es.md#spu) en la referencia.)

* Los **sonidos** son los recursos: hasta 1024 por cartucho, cada uno una secuencia de
  **muestras** (16 bits, estéreo, 44.100 muestras por segundo). Los sonidos viven en el cartucho,
  no en la RAM.
* Los **canales** son los reproductores: hay **16**. A un canal se le asigna un sonido cada vez y
  tiene su propio volumen, velocidad, bandera de bucle y posición. Todos los canales activos se
  mezclan juntos.
* El **volumen global** (`ioports.spu.volume`, de 0 a 2) escala la mezcla final. La sonoridad de
  un canal es su propio volumen (de 0 a 8) por el volumen global.
* Las longitudes y posiciones se cuentan en **muestras**, así que un sonido de 44.100 muestras dura
  un segundo y un fotograma son 735 muestras.
* **El sonido se produce fotograma a fotograma**, al empezar cada fotograma. Las órdenes que das
  durante un fotograma se oyen a partir del siguiente. Nunca hace falta cronometrarlas a nivel de
  muestra.
* Un sonido sin bucle que llega a su final deja el canal **parado**, en la posición 0, listo para
  reutilizarse.

```mermaid
flowchart LR
    A["laser.wav<br/>(16 bits estéreo, 44,1 kHz)"] -->|wav2vircon| B["laser.vsnd"]
    B -->|"packrom, a partir del XML"| C["sonido N<br/>en el cartucho"]
    C -->|"sfx.play(LASER)<br/>music.play(THEME, 0, true)"| D["canal 0..15"]
    D --> E["mezcla x volumen global"]
```

## Registrar sonidos: --#sound

```lua
--#sound BLIP  "assets/blip.wav"
--#sound THEME "assets/theme.wav"
```

Cada `--#sound NAME "path"` añade el sonido al XML del cartucho y crea la global `NAME` con su
número de sonido (0 para el primero, 1 para el siguiente, en el orden del código fuente). Los
scripts de compilación convierten el WAV al archivo `.vsnd` que nombra el XML con `wav2vircon`
(capítulo 4); a mano:

```sh
wav2vircon assets/blip.wav -o obj/blip.vsnd
```

Un sonido en otro formato (MP3, Ogg, FLAC, ...) se puede nombrar directamente: los scripts de
compilación lo convierten con el conversor de la comunidad
[MEDIAtoVIRCON](04-build-pipeline.es.md#otros-formatos-de-recursos-mediatovircon).

Para el compilador, los nombres son constantes de tiempo de compilación: `music.play(THEME, 0)`
con un canal literal se compila a una secuencia lineal de `OUT` sin ninguna búsqueda en tiempo de
ejecución. (No reasignes un nombre de sonido, ni lo uses como variable de bucle o parámetro; el
compilador recurre entonces al camino dinámico, más lento.)

## Preparar archivos WAV

El objetivo seguro, y lo que la documentación de v32lua dice que espera `wav2vircon`, es **PCM de
16 bits, estéreo, 44.100 Hz**. El conversor puede aceptar otros formatos (una de las demos de
v32lua le pasa audio a 48 kHz), y una frecuencia distinta que no se remuestrea suena con el tono y
la velocidad equivocados, así que es preferible convertir como es debido.

Con `ffmpeg`:

```sh
ffmpeg -i music.mp3 -ar 44100 -ac 2 -c:a pcm_s16le theme.wav
```

o en Audacity (fija la frecuencia del proyecto a 44100 Hz, y después File > Export > WAV, signed
16-bit PCM).

Notas prácticas:

* **El tamaño se acumula.** Un minuto de audio estéreo de 16 bits a 44,1 kHz son unos 10 MB. Los
  límites del cartucho son generosos (hasta 1024 sonidos, unos 268 millones de muestras en total),
  pero la música larga da una ROM grande. Recorta los silencios y considera bucles más cortos.
* **Empieza y termina en cero.** Un sonido que empieza o termina lejos de la línea del cero hace
  clic. Haz un fundido en los primeros y últimos milisegundos, y haz que los bucles empiecen y
  terminen en silencio o en puntos coincidentes de la forma de onda.
* **Los efectos de sonido deben ser cortos** (de 0,1 a 1 s) y normalizados, para que ajustes la
  sonoridad con el volumen y no volviendo a exportarlos.
* Fuentes **mono**: para ir sobre seguro, expórtalas como archivos de 2 canales con la misma señal
  en ambos lados, ya que el conversor está documentado para estéreo.

### Un sonido de prueba solo con la biblioteca estándar

Útil para comprobar el proceso de compilación antes de tener audio de verdad. Esto escribe un
pitido de 880 Hz de 0,125 segundos:

```python
import math, struct, wave

RATE = 44100
n = RATE // 8                                   # 0,125 s de muestras
with wave.open("beep.wav", "wb") as w:
    w.setnchannels(2)                           # estéreo
    w.setsampwidth(2)                           # 16 bits
    w.setframerate(RATE)
    frames = bytearray()
    for i in range(n):
        env = min(1.0, i / 200, (n - i) / 800)  # fundido corto de entrada/salida: sin clics
        s = int(12000 * env * math.sin(2 * math.pi * 880 * i / RATE))
        frames += struct.pack("<hh", s, s)      # izquierdo, derecho
    w.writeframes(bytes(frames))
```

El ejemplo de este capítulo tiene un generador más completo
([`make_assets.py`](examples/ch09-sound/make_assets.py)) que escribe un pitido, una «moneda» de
dos tonos y un arpegio de un segundo en bucle.

## music.* y sfx.*

Dos espacios de nombres cubren casi todo el audio de un juego. La diferencia es una *convención*
sobre los canales, no nada del hardware: la música tiene el canal 0 y va en bucle; los efectos
comparten los canales del 1 al 15 y nunca van en bucle.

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

| Argumento | Por defecto | Significado |
|---|---|---|
| `SOUND` | obligatorio | Un nombre de `--#sound` (o un número de sonido) |
| `CHANNEL` | `music`: 0. `sfx`: el siguiente del 1 al 15 | De 0 a 15 |
| `LOOP` | false | Solo `music.play`: repetir al llegar al final |
| `VOL` | 1.0 | Volumen del canal, de 0 a 8 (1.0 = el nivel propio de la grabación) |
| `START` | el principio | Solo `music.play`: posición inicial, en muestras |
| `SPEED` | 1.0 | Solo `sfx.play`: velocidad de reproducción (tono), ver más abajo |

Ejemplos:

```lua
music.play(THEME, 0, true)               -- música en bucle en el canal 0
music.play(THEME, 0, true, 0.6)          -- ... al 60 % del volumen
music.play(THEME, 0, true, 1.0, 44100)   -- ... empezando 1 s dentro del sonido

sfx.play(BLIP)                           -- un efecto en el siguiente canal libre
sfx.play(HIT, nil, 0.8)                  -- al 80 % del volumen (nil = canal por defecto)
sfx.play(HIT, nil, 1.0, 1.5)             -- ... una quinta más agudo (velocidad 1.5)
```

Detalles:

* `music.play` y `sfx.play` devuelven el canal que han usado.
* `sfx.play()` sin canal va rotando **por turnos por los canales del 1 al 15**, así que un efecto
  nunca corta la música. El cursor avanza cada vez en lugar de buscar un canal libre, lo que
  mantiene barata la llamada; si se solapan más de 15 efectos, el que se sustituye es el más
  antiguo. Para los efectos que no deben interrumpirse, dales un canal fijo.
* `sfx` nunca va en bucle. Un efecto sostenido (el zumbido de un motor) es
  `music.play(ENGINE, 3, true)` en un canal que sea tuyo.
* `sfx.stop()` sin argumento detiene solo los canales del 1 al 15; no silencia la música. Para
  detenerlo todo, usa `ioports.spu.cmd("stopall")`.
* `music.resume()` sin argumento reanuda **todos** los canales en pausa. Con un número de canal
  solo actúa si ese canal está *en pausa* (nunca rearranca uno parado ni rebobina uno que está
  sonando).
* `music.playing(ch)` pregunta al hardware y devuelve un booleano de verdad.
* Si todos los argumentos se conocen al compilar, la llamada se convierte en una secuencia corta y
  fija de escrituras en puertos. Con un argumento variable llama a una pequeña rutina del entorno
  de ejecución, lo cual está bien; el resultado es el mismo.

**Alias.** Si prefieres nombres cortos, `play = music.play` declara un alias en tiempo de
compilación: las llamadas posteriores a `play(...)` se compilan exactamente igual que
`music.play(...)`, sin coste en tiempo de ejecución. Un alias es un *nombre*, no un valor (no
puedes meterlo en una tabla ni pasarlo a una función), y se aplica a todo el programa. Las
llamadas que admiten alias son `music.play`, `.pause`, `.resume`, `.stop`, `.playing`, `.volume`
y `sfx.play`, `.stop`, `.volume`.

## Los canales y a quién pertenecen

El hardware tiene 16 canales idénticos. `music` y `sfx` llevan un registro de en qué canales ha
sonado por última vez cada uno (una máscara de 16 bits cada uno), y nada más; solo importa para
las llamadas de volumen sin canal:

```lua
music.play(THEME, 0, true)     -- el canal 0 es ahora «de music»
sfx.play(BLIP)                 -- algún canal 1..15 es ahora «de sfx»

sfx.volume(0.3)                -- baja solo los canales que ha usado sfx
music.volume(0.5)              -- cambia solo los canales de music
music.volume(1.0, 0)           -- el canal 0 en concreto
sfx.volume(0.0, -1)            -- -1 = el volumen global: silencia todo
```

| Llamada | Significado |
|---|---|
| `music.volume(v)` | Todos los canales en los que ha sonado *music* |
| `music.volume(v, n)` | Solo el canal `n` (de 0 a 15) |
| `music.volume(v, -1)` | El volumen global (`ioports.spu.volume`, limitado de 0 a 2) |

`sfx.volume` se comporta igual con los canales propios de sfx. Reproducir en un canal lo reclama
para ese espacio de nombres (y lo libera del otro). Hasta que algo haya sonado,
`music.volume(v)` sin canal no hace nada.

Un plan sensato para un juego: la música en el canal 0, los efectos con `sfx.play`, y uno o dos
canales especiales (un motor, el silbido de una carga) con números fijos del 1 al 15 mediante
`music.play(SND, n, true)`, mantenidos por convención fuera del reparto por turnos.

## Bucles y puntos de bucle

Un sonido va en bucle si la bandera de bucle del canal está activa. `music.play(S, ch, true)` lo
hace por ti. Por defecto el bucle abarca **todo el sonido** (inicio del bucle 0, fin del bucle la
última muestra), que es lo correcto para una grabación hecha para repetirse.

Para una pista con una introducción que suena una vez y un cuerpo que se repite, fija los **puntos
de bucle** en el sonido, en muestras, antes de reproducirlo:

```lua
ioports.spu.sound = THEME                       -- selecciona el SONIDO que se configura
ioports.spu.loopstart = 88200                   -- 2 s de introducción, y luego repite desde aquí
ioports.spu.loopend = ioports.spu.length - 1    -- ... hasta la última muestra
music.play(THEME, 0, true)
```

Los puntos de bucle pertenecen al sonido, no al canal, y persisten hasta que los cambies. Son
índices de muestra inclusivos, y un bucle necesita `loopend > loopstart` para tener efecto.
`ioports.spu.length` es la longitud en muestras del sonido seleccionado.

Por qué a veces una función auxiliar de Lua es mejor que los puertos en bruto: la orden `Play` del
hardware **sobrescribe la bandera de bucle del canal** con la propiedad `soundloop` del propio
sonido (falsa salvo que fijes `ioports.spu.soundloop = true` para ese sonido) y reinicia la
posición, así que una bandera que escribas *antes* de `Play` se pierde. `music.play` lo resuelve
escribiendo la bandera de bucle *después* de la orden de reproducción. Si manejas el chip tú
mismo, debes hacer lo mismo (consulta [los puertos en bruto](#los-puertos-de-la-spu-en-bruto)).

## Volumen y velocidad

* **Volumen.** `VOL` en `music.play` / `sfx.play`, `music.volume`, `sfx.volume`. 1.0 es la
  grabación tal como se grabó; los valores por encima de 1 amplifican (hasta 8 por canal), por
  debajo de 1 atenúan, y 0 silencia. El `ioports.spu.volume` global lo multiplica todo y va de 0 a
  2.
* **Velocidad.** `sfx.play(..., SPEED)` o `ioports.spu.chanspeed`. La velocidad de reproducción
  multiplica tanto el ritmo como el **tono**: 2.0 suena una octava más aguda y el doble de rápido
  (la mitad de largo), 0.5 una octava más grave y a la mitad de velocidad. El rango es de 0 a 128.
  Como un semitono es una razón de 2^(1/12), una función auxiliar de tono ocupa una línea:

```lua
local function pitch(semitones) return 2 ^ (semitones / 12) end

sfx.play(HIT, nil, 1.0, pitch(7))        -- una quinta justa más aguda
sfx.play(HIT, nil, 1.0, pitch(-12))      -- una octava más grave
```

Variar ligeramente la velocidad en cada reproducción (`0.95 + math.random() * 0.1`) elimina gratis
la monotonía de ametralladora de un efecto repetido.

`music.play` no tiene argumento de velocidad. Para cambiar la velocidad de un canal que está
sonando, o ralentizar la música al perder la partida, escribe directamente en el puerto:

```lua
ioports.spu.channel = 0
ioports.spu.chanspeed = 0.5
```

Un **fundido de salida** es un volumen que bajas en cada fotograma:

```lua
local fade = 1.0
function game_loop()
    if fade > 0 then
        fade = fade - 0.01                 -- unos 1,7 s de 1.0 a 0
        if fade < 0 then fade = 0; music.stop() end
        music.volume(fade, 0)
    end
end
```

## Pausa, parada y estado de reproducción

| Quieres | Llamada |
|---|---|
| Pausar un canal | `music.pause(ch)` |
| Reanudar un canal | `music.resume(ch)` (solo si está en pausa) |
| Pausarlo todo, p. ej. una pantalla de pausa | `ioports.spu.cmd("pauseall")` |
| Reanudarlo todo | `ioports.spu.cmd("resumeall")` |
| Detener un canal (rebobina) | `music.stop(ch)` |
| Detener todos los efectos, dejar la música | `sfx.stop()` |
| Detener todos los canales | `ioports.spu.cmd("stopall")` |
| ¿Está sonando el canal 0? | `music.playing(0)` |

El estado de un canal es `0x40` parado, `0x41` en pausa, `0x42` sonando, y se lee con
`ioports.spu.channel = n` y después `ioports.spu.state`.

> [!TIP]
> **Pregunta al hardware, no a una bandera.** Un botón de pausa basado en tu propia variable
> `paused = not paused` se desincroniza en cuanto un sonido termina por sí solo. Alterna en
> función de `music.playing(0)`:
>
> ```lua
> if btnp(4) then
>     if music.playing(0) then music.pause(0) else music.resume(0) end
> end
> ```

Una sutileza que conviene conocer: pausar un canal que ya ha terminado lo deja «en pausa» en la
posición 0, y una reanudación posterior lo *reproduciría desde el principio*. Si pausas por canal
un sonido que puede haber terminado, comprueba antes `music.playing(ch)`. Y si algo que
«reanudaste» vuelve a empezar desde el principio, el canal estaba parado, no en pausa:
normalmente es un sonido que se acabó porque se perdió su bandera de bucle.

## Los puertos de la SPU en bruto

Todos son intrínsecas (un solo `IN`/`OUT`), descritas en la
[API original](https://github.com/wedge1020/v32lua/blob/main/doc/API.md#ioportsspucmd--the-raw-escape-hatch)
y en [api/native-api.md](api/native-api.es.md):

| Puerto | Acceso | Tipo | Significado |
|---|---|---|---|
| `ioports.spu.volume` | L/E | float | Volumen global, de 0 a 2 |
| `ioports.spu.channel` | L/E | entero | Canal seleccionado, de 0 a 15 (sobre el que actúan los puertos `chan*` y `cmd()`) |
| `ioports.spu.sound` | L/E | entero | Sonido seleccionado (sobre el que actúan los puertos de sonido) |
| `ioports.spu.length` | L | entero | Longitud del sonido seleccionado, en muestras |
| `ioports.spu.soundloop` | L/E | booleano | La bandera de bucle por defecto del sonido seleccionado |
| `ioports.spu.loopstart`, `loopend` | L/E | entero | Puntos de bucle del sonido seleccionado |
| `ioports.spu.state` | L | entero | Canal seleccionado: 0x40, 0x41 o 0x42 |
| `ioports.spu.chansound` | L/E | entero | Sonido asignado al canal seleccionado |
| `ioports.spu.chanvolume` | L/E | float | Volumen del canal, de 0 a 8 |
| `ioports.spu.chanspeed` | L/E | float | Velocidad del canal, de 0 a 128 |
| `ioports.spu.chanloop` | L/E | booleano | Bandera de bucle del canal |
| `ioports.spu.chanpos` | L/E | entero | Posición del canal, en muestras |
| `ioports.spu.cmd(mode)` | llamada | | `"play"`, `"pause"`, `"stop"` actúan sobre el canal seleccionado; `"pauseall"`, `"resumeall"` (también escrito `"resume"`) y `"stopall"` (también `"allstop"`) actúan sobre todos los canales. Sin modo significa `"play"`. |

Hay dos tipos de selección: `channel` para los puertos de canal, `sound` para los puertos de
sonido. Olvidar cuál has seleccionado es el error clásico.

**La regla del orden de escritura.** Tres comportamientos del hardware, todos silenciosos cuando
se incumplen, definen el orden correcto para arrancar un sonido en un canal:

1. Un sonido solo se puede **asignar a un canal parado**; una asignación a un canal que está
   sonando o en pausa se ignora sin avisar.
2. La **orden `play` sobrescribe la bandera de bucle y la posición del canal** (con la bandera de
   bucle del sonido y 0). Todo lo escrito antes se pierde.
3. Así que la bandera de bucle y una posición inicial se escriben **después** de `play`.

```lua
local function raw_play(ch, snd, vol, speed, loop)
    ioports.spu.channel = ch
    ioports.spu.cmd("stop")              -- 1: asegúrate de que está parado...
    ioports.spu.chansound = snd          -- ...y después asigna
    ioports.spu.chanvolume = vol
    ioports.spu.chanspeed = speed
    ioports.spu.cmd("play")
    ioports.spu.chanloop = loop          -- 3: DESPUÉS de play (escríbelo aunque sea false)
    -- ioports.spu.chanpos = 44100       -- 3: un salto de posición también va después de play
end
```

Esta es exactamente la secuencia que `music.play` y `sfx.play` generan por ti, que es el motivo
principal para usarlas. Recurre a los puertos en bruto para lo que no cubren: fundidos cruzados,
saltos de posición exactos a nivel de muestra, puntos de bucle por canal, leer la posición para un
visualizador.

Tampoco hay una orden de hardware «resume» para un solo canal: `resume` es `play` aplicado a un
canal *en pausa* (continúa sin alterar la posición ni el bucle), y por eso `music.resume(ch)`
comprueba primero el estado. En un canal que está sonando, `play` vuelve a lanzarlo desde el
principio.

## La biblioteca auxiliar de audio

[`lib/audio.lua`](https://github.com/wedge1020/v32lua/blob/main/lib/audio.lua)
(`--#include "audio.lua"`) es un port del `audio.h` de la biblioteca de C de Vircon32. Es un
envoltorio fino de «seleccionar y después actuar» sobre los puertos en bruto, pensado para quien
viene de código en C, y **no** lleva la contabilidad de canales que hacen `music`/`sfx`. Piezas
útiles:

| Función | Qué hace |
|---|---|
| `select_sound(id)`, `select_channel(id)` | Escriben los puertos de selección |
| `set_sound_loop(bool)`, `set_sound_loop_start(n)`, `set_sound_loop_end(n)` | Ajustes de bucle del sonido seleccionado |
| `set_channel_volume(v)`, `set_channel_speed(s)`, `set_channel_position(n)`, `set_channel_loop(bool)` | Ajustes del canal seleccionado (posición y bucle **después** de `play_channel`) |
| `assign_channel_sound(ch, snd)` | Selecciona el canal y asigna el sonido (solo canales parados) |
| `play_channel(ch)`, `pause_channel(ch)`, `stop_channel(ch)` | Órdenes sobre un solo canal |
| `pause_all_channels()`, `resume_all_channels()`, `stop_all_channels()` | Todos los canales |
| `play_sound_in_channel(snd, ch)` | Selecciona, asigna y reproduce |
| `play_sound(snd)` | Busca el primer canal *parado* (de 0 a 15), reproduce ahí y devuelve el canal, o -1 si todos están ocupados |
| `get_channel_state(ch)`, `get_channel_position(ch)`, `get_channel_speed(ch)` | Consultas |
| `set_global_volume(v)`, `get_global_volume()` | `ioports.spu.volume` |

También define `sound_channels` (16) y las tres constantes de estado `channel_stopped`,
`channel_paused`, `channel_playing`. Ten en cuenta que `play_sound()` usará sin problema el canal
0; si también usas `music.play`, reserva tú el canal 0 para la música. Para el código del juego,
`sfx.play()` es la opción más barata en un camino crítico.

## Música con V32SYNTH

Este capítulo empezaba diciendo que la SPU no tiene sintetizador: la música es una grabación
larga, y una grabación cuesta 176.400 bytes de cartucho por segundo. **V32SYNTH** cambia la
segunda mitad de esa frase. Es un pequeño sintetizador de tonos, compartido por todos los
lenguajes de las herramientas v32, que guarda la música como *notas*: escribes un archivo de texto
`.tone` (instrumentos, y canciones en MML, el lenguaje de notas de los ordenadores antiguos), el
compilador lo convierte en una tabla de notas más un sonido corto en bucle por cada forma de onda,
y un reproductor del entorno de ejecución arranca y modula esos sonidos en los canales 4 a 15 de
la SPU, fotograma a fotograma. La SPU sigue haciendo la mezcla; el sintetizador solo hace lo que
hacen `sfx.play` e `ioports.spu.chanspeed`, sesenta veces por segundo.

[`examples/ch09-sound/synth/`](examples/ch09-sound/synth/) toca una melodía de dos formas, como
notas de V32SYNTH y como una grabación hecha a partir del mismo archivo, y A alterna entre ellas,
para que puedas oír que coinciden y ver lo que cuesta cada una.

### El archivo .tone

`tune.tone` tiene siete instrumentos, una canción en bucle de ocho compases y dos efectos (aquí
acortado):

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

Un instrumento es una forma de onda (`sine`, `triangle`, el `nestri` al estilo de la NES, `saw`,
`square`, `pulse25`, `pulse12`, `noise`, `pnoise`, y ocho más suaves, `epiano`, `organ`,
`strings`, `reed`, `flute`, `brass`, `marimba` y `choir`, que requieren v32lua `20261219-dev` o
posterior), un volumen y una envolvente: `adsr=1,8,0.6,8`
sube en 1 fotograma, baja en 8 hasta el 60 %, se mantiene, y se desvanece en 8 fotogramas cuando
termina la nota. `vibrato`, `slide` (el bombo es un seno que se desliza hacia abajo) y `pitch`
(cada nota del charles es un `c8`) le dan forma. Una línea de canal es MML: `c d e f g a b` son
notas, `8` una corchea, `>` `<` subir y bajar una octava, `l8` la duración por defecto,
`[ ... ]2` una repetición, `|` solo para facilitar la lectura. El formato completo está en el
`doc/V32SYNTH.md` de v32lua; `v32tone check tune.tone` comprueba un archivo y `v32tone render
tune.tone theme theme.wav` lo toca sin cartucho.

### --#tone y synth.*

```lua
--#tone tunes "tune.tone"

function init()
    synth.play(tunes.theme)                 -- la canción, en las voces de música
end

function game_loop()
    if btnp(6) then synth.sfx(tunes.coin) end   -- un efecto, por encima de la música
    if btnp(7) then synth.sfx(tunes.jump) end
    -- ... dibujar ...
end
```

La indicación lee el archivo (un error nombra el archivo y la línea), escribe las formas de onda
como archivos `.vsnd` junto al XML y las incluye en él (sin paso de `wav2vircon`), y da un nombre a
cada canción, efecto e instrumento: `tunes.theme`, `tunes.coin`, `tunes.lead`. Son números que
rellena el compilador; no hay ninguna tabla `tunes` en tiempo de ejecución. El reproductor avanza
solo al final de cada `game_loop()` (o en cada `system.wait()`), así que no hay ninguna llamada de
actualización que olvidar. El resto de la API es `synth.stop([cue])`, `synth.playing([cue])`,
`synth.volume(0..15)` y `synth.note(voice, tunes.lead, note [, frames [, vol]])` para tocar una
nota desde el código. `synth.volume(level, "music")` y `synth.volume(level, "sfx")` bajan solo
la canción o solo los efectos, y `synth.voicevolume(voice, level)` una voz (hace falta v32lua
`20261221-dev` o posterior).

El sintetizador es dueño de los **canales 4 a 15**. Con `--#tone` en el programa, `music.play`
sigue usando por defecto el canal 0 y `sfx.play()` sin canal rota por turnos solo por los canales
**1 a 3**, así que nunca se encuentran; un canal que nombres tú debería ser uno del 0 al 3.

### La misma melodía, grabada

La grabación sale del mismo archivo. `MEDIAtoVIRCON`, que convierte imágenes y WAV para el
cartucho, también toca archivos `.tone`, y su salida es el propio audio del sintetizador, muestra
a muestra:

```sh
$ MEDIAtoVIRCON -o obj/tune.wav tune.tone          # la primera canción, una pasada: 13,72 s
$ MEDIAtoVIRCON -o tune.vsnd tune.tone             # o directamente a VSND
$ MEDIAtoVIRCON --song theme --loops 2 -o long.wav tune.tone
```

`synth.lua` la carga con `--#sound TUNE "obj/tune.wav"` y la reproduce con
`music.play(TUNE, 0, true)`: una pasada de una canción en bucle enlaza limpiamente con su propio
principio. El `Makefile` de la carpeta crea `obj/tune.wav` y después compila como siempre
(`make`; sin `MEDIAtoVIRCON`, `make MEDIA_WAV='v32tone render
tune.tone theme obj/tune.wav'`).

### Lo que cuesta cada una

Medido con este ejemplo: el cartucho compilado con solo una de las dos, y el tiempo de CPU por
fotograma en `v32sim` (`--frame-stats`), comparado con el mismo programa sin sintetizador:

| | V32SYNTH | grabada |
|---|---|---|
| la canción | notas y reproductor: 9.392 bytes de programa | 2.419.632 bytes (13,72 s) |
| las formas de onda | 21.600 bytes (16.400 de ellos de `noise`) | ninguna |
| el cartucho | 50.176 bytes | 2.438.816 bytes |
| CPU por fotograma | unos 1.060 ciclos (0,42 % de 250.000) | ninguna: la toca la SPU |
| cambiar el tempo, los instrumentos | editar el `.tone` | volver a grabarla |
| cómo puede sonar | chiptune: diecisiete formas de onda | cualquier cosa |

La melodía del sintetizador es unas **50 veces más pequeña**, y una canción más larga solo añade
sus notas. Su precio son unos 1.000 ciclos por fotograma y el propio sonido: ondas cuadradas
y ruido. Ambas pueden convivir en un juego: el sintetizador para la música y los efectos, y
grabaciones para una voz o una sintonía, en los canales 0 a 3.

### MIDI

La música escrita en un secuenciador puede entrar como un archivo MIDI estándar:

```sh
$ MEDIAtoVIRCON song.mid                           # song.tone (canción "main"), junto a song.mid
$ MEDIAtoVIRCON --grid 32 --voices 6 song.mid      # rejilla más fina, como mucho 6 canales
```

Las notas se redondean a la rejilla, los acordes se reparten entre canales, y cada nota recibe un
instrumento inicial a partir de su programa General MIDI (el canal de percusión se convierte en
bombo, caja, charles y tom). Edita el `.tone` a tu gusto y pásalo a `--#tone`.
`v32tone midi song.mid` hace lo mismo.

## Juntándolo todo

[`examples/ch09-sound/`](examples/ch09-sound/) es una pequeña prueba de sonido con audio generado:

* [`make_assets.py`](examples/ch09-sound/make_assets.py), solo con la biblioteca estándar, escribe
  tres WAV estéreo de 16 bits a 44,1 kHz en `assets/` (los archivos generados están incluidos en
  el repositorio): `beep.wav` (0,12 s), `coin.wav` (0,25 s) y `loop.wav`, un arpegio de cuatro
  notas de un segundo hecho para repetirse sin clics.
* [`soundtest.lua`](examples/ch09-sound/soundtest.lua) los registra con `--#sound`, arranca
  `loop.wav` como música en bucle en el canal 0 en `init()`, y responde al mando:

| Botón | Qué hace |
|---|---|
| A | `sfx.play(BEEP)` |
| B | `sfx.play(COIN, nil, 1.0, 1.5)`: la moneda una quinta más aguda |
| X | `sfx.play(BEEP, nil, 1.0, 0.5)`: el pitido una octava más grave |
| Start | Pausa o reanuda la música (alternando según `music.playing(0)`) |
| Y | Detiene y vuelve a arrancar la música |
| Arriba / Abajo | Volumen de la música (`music.volume(v, 0)`) |
| L / R | Velocidad de la música, mediante `ioports.spu.chanspeed` |

En pantalla muestra el volumen y la velocidad, si el canal 0 está `PLAYING`/`PAUSED`/`STOPPED`
(leído de `ioports.spu.state`), una barra de posición de la música (`ioports.spu.chanpos` sobre
`ioports.spu.length`) y una fila de 16 cuadrados, uno por canal, verdes cuando suenan y amarillos
cuando están en pausa. Pulsa A repetidamente y verás los efectos recorrer los canales 1 a 15
mientras el canal 0 mantiene la música.

Compila como siempre (capítulo 4), o simplemente compila para comprobarlo:

```sh
cd examples/ch09-sound
v32lua --no-build-scripts -o obj/soundtest.asm soundtest.lua
wav2vircon assets/beep.wav -o obj/beep.vsnd      # y coin, loop
```

<details>
<summary>Listado: soundtest.lua</summary>

```lua
--#title "Sound test (chapter 9)"
--#version "1.0"
--#sound BEEP "assets/beep.wav"
--#sound COIN "assets/coin.wav"
--#sound LOOP "assets/loop.wav"

local music_vol   = 0.6
local music_speed = 1.0

local function start_music()
    music.play(LOOP, 0, true, music_vol)        -- canal 0, en bucle
    ioports.spu.channel = 0
    ioports.spu.chanspeed = music_speed         -- music.play() no tiene argumento de velocidad
end

function init()
    ioports.gpu.bgcolor = 0xFF101830
    start_music()
end

function game_loop()
    ioports.gpu.clear()

    -- efectos: sfx.play(sound [, channel [, volume [, speed]]])
    if btnp(5) then sfx.play(BEEP) end
    if btnp(6) then sfx.play(COIN, nil, 1.0, 1.5) end
    if btnp(7) then sfx.play(BEEP, nil, 1.0, 0.5) end

    -- controles de reproducción de la música
    if btnp(4) then
        if music.playing(0) then music.pause(0) else music.resume(0) end
    end
    if btnp(8) then
        music.stop(0)
        start_music()
    end

    -- volumen y velocidad, repitiendo mientras se mantiene (contadores de fotogramas, capítulo 8)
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

    -- estado
    print(10, 10, "VOLUME")
    print(100, 10, music_vol)
    print(10, 30, "SPEED")
    print(100, 30, music_speed)

    ioports.spu.channel = 0
    local st = ioports.spu.state                -- 0x40 parado, 0x41 en pausa, 0x42 sonando
    if st == 0x42 then
        print(10, 50, "PLAYING")
    elseif st == 0x41 then
        print(10, 50, "PAUSED")
    else
        print(10, 50, "STOPPED")
    end

    -- barra de posición de la música (muestras)
    ioports.spu.sound = LOOP
    local len = ioports.spu.length
    local pos = ioports.spu.chanpos
    rectfill(10, 90, 330, 100, rgba(50, 50, 70))
    rectfill(10, 90, 10 + 320 * pos / len, 100, rgba(90, 200, 255))

    -- mapa de canales: un cuadrado por canal, encendido cuando suena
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

Comportamiento esperado: un suave arpegio de cuatro notas suena en bucle desde el principio; A, B
y X tocan efectos cortos por encima; Start lo pausa (el estado cambia a `PAUSED` y la barra de
posición se congela) y lo reanuda; Y lo vuelve a empezar desde el principio.

Cosas que probar: dale una introducción a `loop.wav` fijando `loopstart` como en la sección de
bucles; sustituye `sfx.play(BEEP)` por `sfx.play(BEEP, 5)` y verás un efecto tras otro caer en el
mismo canal; cambia `chanspeed` para ver cómo el tono y el tempo se mueven juntos.

---

← [8. Entrada](08-input.es.md) · [Índice](README.es.md) · [10. Tutorial: Pong](10-tutorial-pong.es.md) →
