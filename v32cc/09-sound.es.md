[English](09-sound.md) | **Español** | [Français](09-sound.fr.md)

# 9. Sonido

Vircon32 tiene un chip de sonido, la **SPU**, que hace un solo trabajo: mezcla hasta dieciséis **canales**, cada uno reproduciendo un **sonido** del cartucho, en un flujo estéreo a 44.100 muestras por segundo. Un programa nunca produce muestras. Elige un sonido, fija el volumen y la velocidad de un canal y dice *reproduce*; la SPU hace el resto, fotograma tras fotograma, sin más ayuda. Este capítulo explica ese modelo y las funciones de `audio.h` que lo manejan, y luego construye sobre él: efectos de un solo disparo con un poco de variación de tono, un canal para cada tipo de efecto para que no se corten entre sí, música que se repite en bucle y se funde entre escenas, un **cartucho de prueba de sonido** y un pequeño **gestor de sonido** en C que usan los juegos posteriores de la serie. Termina con lo que cuesta el sonido en ROM y los errores que todo el mundo comete una vez.

Necesitas el [capítulo 4](04-the-build-pipeline.es.md) (la indicación `#sound` y la compilación) y el [capítulo 6](06-game-loop-and-timing.es.md) (el fotograma). La entrada aquí usa el `Pad` del [capítulo 8](08-input.es.md). El lado del hardware está en la [referencia de ensamblador](../asmref.es.md#spu). Los programas están en [`examples/ch09-sound/`](examples/ch09-sound/README.es.md); compila cada uno con `v32cc NAME.c -o obj/NAME.asm --rom-xml obj/NAME.xml && ./Make.sh`. Donde este capítulo muestra líneas del **registro de la SPU**, salen de `v32orun --bios $V32_BIOS --cart bin/NAME.v32 -f 400 -s`, que imprime cada escritura que hace un programa en los puertos de la SPU (el [capítulo 17](17-debugging.es.md) trata los ejecutores).

## Contenido

- [El modelo de la SPU](#el-modelo-de-la-spu)
  - [Sonidos, canales y los seleccionados](#sonidos-canales-y-los-seleccionados)
  - [Qué pertenece al sonido y qué al canal](#qué-pertenece-al-sonido-y-qué-al-canal)
  - [El sonido ocurre en el límite entre fotogramas](#el-sonido-ocurre-en-el-límite-entre-fotogramas)
- [Meter sonidos en el cartucho](#meter-sonidos-en-el-cartucho)
  - [Los archivos WAV](#los-archivos-wav)
  - [Mono, estéreo y frecuencias](#mono-estéreo-y-frecuencias)
- [Reproducir un sonido](#reproducir-un-sonido)
  - [play_sound y el canal que elige](#play_sound-y-el-canal-que-elige)
  - [Cuando no hay canal libre](#cuando-no-hay-canal-libre)
  - [play_sound_in_channel](#play_sound_in_channel)
  - [Un canal conserva lo que le diste](#un-canal-conserva-lo-que-le-diste)
- [Parámetros](#parámetros)
  - [Volumen](#volumen)
  - [La velocidad es el tono](#la-velocidad-es-el-tono)
  - [Bucles y puntos de bucle](#bucles-y-puntos-de-bucle)
  - [Posición](#posición)
- [Detener, pausar y reanudar](#detener-pausar-y-reanudar)
- [Preguntar a un canal: get_channel_state](#preguntar-a-un-canal-get_channel_state)
- [Un cartucho de prueba de sonido](#un-cartucho-de-prueba-de-sonido)
- [Efectos](#efectos)
  - [Efectos de un solo disparo](#efectos-de-un-solo-disparo)
  - [Variación de tono](#variación-de-tono)
  - [Un canal para cada tipo de efecto](#un-canal-para-cada-tipo-de-efecto)
- [Música](#música)
  - [Repetir una pista en bucle](#repetir-una-pista-en-bucle)
  - [Cambios de escena y fundidos](#cambios-de-escena-y-fundidos)
- [Un gestor de sonido](#un-gestor-de-sonido)
- [Lo que cuesta el sonido: ROM](#lo-que-cuesta-el-sonido-rom)
- [Música con V32SYNTH](#música-con-v32synth)
  - [El archivo .tone](#el-archivo-tone)
  - [#tone y el reproductor](#tone-y-el-reproductor)
  - [La misma melodía, grabada](#la-misma-melodía-grabada)
  - [Lo que cuesta cada una](#lo-que-cuesta-cada-una)
  - [MIDI](#midi)
- [Errores comunes](#errores-comunes)
- [Resumen](#resumen)

## El modelo de la SPU

```mermaid
flowchart LR
    subgraph cart [Cartucho]
        s0["sonido 0"]
        s1["sonido 1"]
        s2["sonido 2 ..."]
    end
    bios["sonido -1 de la BIOS<br/>(la sintonía de arranque)"]
    subgraph spu [SPU]
        c0["canal 0"]
        c1["canal 1"]
        c15["canal 15"]
    end
    cart --> spu
    bios --> spu
    c0 --> mix(("mezcla"))
    c1 --> mix
    c15 --> mix
    mix --> gv["x volumen global"] --> out(["estéreo, 44.100 Hz"])
```

### Sonidos, canales y los seleccionados

Un **sonido** es un recurso del cartucho: una secuencia de muestras estéreo de 16 bits a 44.100 Hz, numerados 0, 1, 2 en el orden de las indicaciones `#sound` ([capítulo 4](04-the-build-pipeline.es.md)). Un cartucho puede llevar hasta 1024. Hay además un sonido que no es tuyo: **el sonido -1 es el sonido propio de la BIOS**, la sintonía del logotipo de arranque, que es lo que la BIOS reproduce en el canal 0 (la primera línea de cada registro de la SPU de más abajo es la BIOS iniciándolo, en el fotograma 30).

Un **canal** es un reproductor: tiene asignado un sonido, tiene un volumen y una velocidad, y tiene un estado (detenido, en pausa, reproduciendo) y una posición en su sonido. Hay **16**, numerados de 0 a 15 (`sound_channels` en `audio.h`), y un sonido que suena en un canal no afecta a los demás, así que pueden sonar hasta dieciséis sonidos a la vez.

Los puertos de configuración de la SPU trabajan sobre un sonido *seleccionado* o un canal *seleccionado*, igual que los de la GPU trabajan sobre la textura y la región seleccionadas. `select_sound( n )` elige qué sonido cambian las funciones `set_sound_*`; `select_channel( c )` elige qué canal cambian las funciones `set_channel_*` y los comandos de reproducir y detener. Casi todas las funciones de `audio.h` seleccionan por ti; las excepciones son las de fijar valores, que usan lo que esté seleccionado.

### Qué pertenece al sonido y qué al canal

Esta es la parte del modelo que sorprende a la gente:

| Propiedad | Pertenece a | Se fija con | Valor predeterminado |
|---|---|---|---|
| bucle activado o no *al empezar a reproducir* | el **sonido** | `set_sound_loop` | desactivado |
| inicio y fin del bucle (en muestras) | el **sonido** | `set_sound_loop_start`, `set_sound_loop_end` | 0 y la última muestra |
| volumen | el **canal** | `set_channel_volume` | **0,5** (rango de 0,0 a 8,0) |
| velocidad | el **canal** | `set_channel_speed` | 1,0 (rango de 0,0 a 128,0) |
| posición | el **canal** | `set_channel_position` | 0 |
| bucle activado o no *ahora* | el **canal** | `set_channel_loop` | se copia del sonido al reproducir |
| el volumen maestro | la **SPU** | `set_global_volume` | 1,0 (rango de 0,0 a 2,0) |

Lo que oyes es `global volume x channel volume x the samples`. Un canal nuevo está a **medio volumen** (0,5), no al completo, y un efecto que pones a 1,0 suena el doble de fuerte que uno que dejaste como estaba. Los valores fuera de rango se recortan, y lo que no tiene sentido (un número de canal 40) se ignora sin error, como en toda la SPU ([valores incorrectos](../asmref.es.md#spu)).

### El sonido ocurre en el límite entre fotogramas

La SPU genera el audio de un fotograma, 735 muestras, **al empezar el fotograma**, y hace avanzar esa cantidad a cada canal que está sonando. Lo que el programa hace durante un fotograma se oye a partir del siguiente, como un único lote, en el orden en que se emitió. Dos consecuencias: un comando tiene efecto como mucho un fotograma (16,7 ms) tarde, cosa que nadie oye, y dos comandos en el mismo fotograma se aplican juntos, que es por lo que "detener y luego reproducir" en un fotograma es un reinicio.

## Meter sonidos en el cartucho

### Los archivos WAV

La indicación del cartucho es `#sound NAME "path.wav"` ([capítulo 4](04-the-build-pipeline.es.md#las-cuatro-indicaciones-de-cartucho)): da a `NAME` el número del sonido y pone el archivo en el XML, y la compilación generada lo convierte con el `wav2vircon` oficial en un `.vsnd` (MP3, Ogg, FLAC y otros formatos van al conversor de la comunidad [MEDIAtoVIRCON](04-the-build-pipeline.es.md#otros-formatos-de-medios-mediatovircon)). Pon las indicaciones en una cabecera que incluyan todos los programas. [`sounds.h`](examples/ch09-sound/sounds.h):

```c
#sound SND_BEEP      "assets/beep.wav"
#sound SND_EXPLOSION "assets/explosion.wav"
#sound SND_JUMP      "assets/jump.wav"
#sound SND_MUSIC     "assets/music.wav"

#define SOUND_COUNT 4
```

Los cuatro archivos WAV los escribe [`make_assets.py`](examples/ch09-sound/make_assets.py) (Python con `numpy` y el módulo estándar `wave`), así que puedes ver exactamente cómo se hace cada uno, y cambiarlo:

```text
$ python3 make_assets.py
wrote assets/beep.wav: 6615 samples, 1 channel(s)
wrote assets/explosion.wav: 30869 samples, 1 channel(s)
wrote assets/jump.wav: 11025 samples, 1 channel(s)
wrote assets/music.wav: 158760 samples, 2 channel(s)

music.wav: intro = 17640 samples, body = 141120 samples, total = 158760
loop start = 17640, loop end = 158759 (the last sample)
```

| Archivo | Cómo se hace | Duración |
|---|---|---|
| `beep.wav` | una senoide de 880 Hz con un desvanecimiento | 0,15 s |
| `explosion.wav` | ruido blanco a través de un filtro paso bajo cuya frecuencia de corte baja, con un decaimiento rápido | 0,70 s |
| `jump.wav` | una senoide que barre de 300 a 900 Hz, con un poco de tercer armónico | 0,25 s |
| `music.wav` | un arpegio de un pulso (la introducción) y luego un cuerpo de ocho notas con el bajo a la izquierda y la melodía a la derecha; cada nota se desvanece hasta cero antes de la siguiente | 3,6 s |

### Mono, estéreo y frecuencias

La serie usa la interfaz oficial de `wav2vircon`: `wav2vircon in.wav -o out.vsnd`, con `-r RATE` para la frecuencia de salida (de 1000 a 100000 Hz; **la predeterminada es 44100, la frecuencia propia de la consola**, y `-r 0` conserva la frecuencia de entrada) y `-v` para los detalles. Lee los archivos WAV a través de SDL, y la entrada segura es PCM normal de 16 bits.

- **Mono o estéreo: al cartucho le da igual.** Un `.vsnd` es *siempre* estéreo de 16 bits; `wav2vircon` convierte un archivo mono en estéreo dando la misma señal a los dos oídos. Un archivo mono ocupa la mitad en disco y en el WAV, y exactamente lo mismo en la ROM. Usa estéreo solo cuando los dos lados son distintos, como en la música de aquí.
- **Mantén la fuente a 44.100 Hz.** La SPU toma 44.100 muestras por segundo sea cual sea el archivo. Un sonido convertido a otra frecuencia y que la conserva (`-r 0`) sonaría a la velocidad equivocada, así que deja que la herramienta lo remuestree a 44.100 y, si necesitas un sonido más grave o más agudo, cambia la **velocidad del canal**.
- **Cada muestra cuesta 4 bytes en el cartucho**, el tamaño de una trama estéreo de 16 bits. [Más abajo](#lo-que-cuesta-el-sonido-rom) están los tamaños reales.

## Reproducir un sonido

### play_sound y el canal que elige

`int play_sound( int sound_id )` es la función que quieren la mayoría de los programas. Recorre los canales desde el 0 hacia arriba buscando uno cuyo estado sea *detenido*, le asigna el sonido, lo inicia y **devuelve el número del canal** que eligió. [`beep.c`](examples/ch09-sound/beep.c) es el programa entero:

```c
int last_channel = -2;       // -2: todavía no ha sonado nada

int main( void )
{
    while( 1 )
    {
        select_gamepad( 0 );

        // un valor de 1 es el primer fotograma de una pulsación: un pitido por pulsación, se mantenga A lo que se mantenga
        if( gamepad_button_a() == 1 )
            last_channel = play_sound( SND_BEEP );

        // ... dibuja la cuenta y last_channel ...
        end_frame();
    }
}
```

El registro de una pulsación de A:

```text
F30 SPU SelectedChannel = 0 (0x0)
F30 SPU ChannelAssignedSound = -1 (0xFFFFFFFF)
F30 SPU Command = 48 (0x30)
F301 SPU SelectedChannel = 0 (0x0)
F301 SPU ChannelAssignedSound = 0 (0x0)
F301 SPU Command = 48 (0x30)
```

Las tres primeras líneas son la BIOS: canal 0, sonido -1, comando `0x30` (`SPUCommand_PlaySelectedChannel`, [comandos](../asmref.es.md#comandos-de-la-spu)). Las tres últimas son `play_sound`: seleccionó el canal 0 (libre, porque el sonido del logotipo terminó hace mucho), asignó el sonido 0 y lo reprodujo. Esas tres escrituras son *todo* lo que es reproducir un sonido. El volumen y la velocidad del canal no se escribieron, así que el sonido sonó con los valores predeterminados.

Como `play_sound` toma el primer canal detenido, el número que devuelve depende de qué más esté sonando. Dos explosiones separadas por tres fotogramas (cada una dura 42 fotogramas) usan los canales 0 y 1:

```text
F301 SPU SelectedChannel = 0 (0x0)
F301 SPU ChannelAssignedSound = 1 (0x1)
F301 SPU Command = 48 (0x30)
F304 SPU SelectedChannel = 1 (0x1)
F304 SPU ChannelAssignedSound = 1 (0x1)
F304 SPU Command = 48 (0x30)
```

(Eso es `channels.c`, reproduciendo la explosión dos veces). El programa sabe qué canal le tocó por el valor devuelto, y puede guardarlo para detener o cambiar ese sonido más tarde.

### Cuando no hay canal libre

Si los dieciséis canales están ocupados, `play_sound` **no reproduce nada y devuelve -1**. No hay error ni sonido. [`channels.c`](examples/ch09-sound/channels.c) lo hace visible: pulsa A dieciocho veces, con dos fotogramas de separación, con la explosión de 42 fotogramas:

![La pantalla de channels.c: 18 pulsaciones, el último play_sound devolvió -1, 2 rechazados, los 16 canales sonando](images/ch09-channels-full.png)

Las primeras dieciséis pulsaciones ocuparon los canales 0 a 15, y las dos últimas no encontraron ninguno. Un juego que reproduce un sonido que no se puede permitir perder (la sintonía de fin de partida) no debe dejarlo al azar: consulta [un canal para cada tipo de efecto](#un-canal-para-cada-tipo-de-efecto).

> [!NOTE]
> `play_sound` encuentra un canal mirando el estado *detenido*. Un canal **en pausa** no está libre, y un sonido **en bucle** nunca se detiene por sí solo, así que un sonido en bucle iniciado con `play_sound` ocupa algún canal (el primero que hubiera) hasta que lo detienes. Para la música, usa un canal propio.

### play_sound_in_channel

`void play_sound_in_channel( int sound_id, int channel_id )` es lo mismo sin la búsqueda: tú dices qué canal. Selecciona el canal, asigna el sonido y lo reproduce. No devuelve nada, y tiene una pega que merece su propia advertencia.

> [!WARNING]
> **El sonido de un canal solo se puede cambiar mientras el canal está detenido.** Si el canal está sonando (o en pausa), la asignación se ignora en silencio, y el comando de reproducir **reinicia el sonido anterior** desde el principio. `play_sound_in_channel( SND_JUMP, 3 )` sobre un canal que está reproduciendo la explosión reinicia la *explosión*.

El registro muestra las dos mitades. Este programa reproduce la explosión en el canal 3 en el fotograma 5 y el salto en el mismo canal en el fotograma 10, mientras la explosión todavía suena. Leyendo el estado del canal en cada fotograma:

| fotograma | lo que hizo el programa | estado | sonido asignado | posición |
|---|---|---|---|---|
| 5 | `play_sound_in_channel( SND_EXPLOSION, 3 )` | detenido | -1 | 0 |
| 6 a 9 | | sonando | 1 (explosión) | 735, 1470, ... |
| 10 | `play_sound_in_channel( SND_JUMP, 3 )` | sonando | 1 | 3675 |
| 11 | | sonando | **1, sigue siendo la explosión** | **735: reiniciado** |

La solución es detener primero el canal (`stop_channel( c )`, y luego `play_sound_in_channel`), lo que tiene efecto dentro del fotograma en el orden de los comandos, o dar a cada sonido su propio canal. El gestor de sonido de [más abajo](#un-gestor-de-sonido) hace lo primero, y la tabla de efectos lo segundo.

### Un canal conserva lo que le diste

El volumen, la velocidad y el sonido asignado **pertenecen al canal y se quedan** después de que el sonido termine y después de una detención. Detener rebobina la posición a 0 y nada más. Un programa que puso el canal 3 a volumen 2,0 y velocidad 1,5 para un salto encontrará el siguiente sonido del canal 3 a volumen 2,0 y velocidad 1,5. Leyendo el canal tras una detención y una nueva reproducción, en la misma ejecución que antes:

| fotograma | lo que hizo el programa | volumen | velocidad | estado | posición |
|---|---|---|---|---|---|
| 20 | | 0.5 | 1.0 | sonando | 7350 |
| 20 | `set_channel_volume( 2.0 )`, `set_channel_speed( 1.5 )` | | | | |
| 21 | | 2.0 | 1.5 | sonando | 8452 (735 x 1,5 más) |
| 30 | `stop_channel( 3 )` | 2.0 | 1.5 | sonando | 18375 |
| 31 | | 2.0 | 1.5 | detenido | 0 |
| 32 | `play_sound_in_channel( SND_JUMP, 3 )` | 2.0 | 1.5 | detenido | 0 |
| 33 | | 2.0 | 1.5 | **sonando** | 1102 |

Así que fija el volumen y la velocidad **cada vez que reproduzcas**, salvo que el canal solo haya tenido nunca un uso.

## Parámetros

### Volumen

`set_channel_volume( float )` fija el volumen de un canal, de 0,0 (silencio) a 8,0 (ocho veces el nivel del archivo, lo que satura con cualquier archivo grabado fuerte). El valor predeterminado es 0,5. `set_global_volume( float )` escala *todo*, de 0,0 a 2,0, y es para una pantalla de opciones; `get_global_volume()` lo lee. El volumen de un canal se puede cambiar mientras suena, que es como funciona un fundido ([más abajo](#cambios-de-escena-y-fundidos)).

> [!TIP]
> Elige los niveles de tus efectos una vez, en una tabla, con el más fuerte en torno a 1,0, y deja el volumen global en 1,0. Equilibrar de oído, con un `set_channel_volume` enterrado en una función cada vez, es como un juego acaba con un pitido más fuerte que su explosión.

### La velocidad es el tono

`set_channel_speed( float )` dice cuántas muestras del sonido consume el canal por cada muestra de salida. **1,0 es el archivo tal como se grabó, 2,0 lo reproduce el doble de rápido y una octava más agudo (y la mitad de largo), y 0,5 una octava más grave y el doble de largo.** Es un control de velocidad de cinta: el tono y la duración se mueven juntos. El rango es de 0,0 a 128,0. En la [prueba de sonido](#un-cartucho-de-prueba-de-sonido) lo puedes oír: fija la velocidad con IZQUIERDA y DERECHA y pulsa A.

La posición del canal avanza `735 x speed` muestras por fotograma; a 1,5 eso son los 1102 de antes. `get_channel_speed( c )` la vuelve a leer.

### Bucles y puntos de bucle

El bucle es donde importa la división del modelo entre sonido y canal. El bucle se fija **en el sonido**, antes de reproducir:

```c
select_sound( SND_MUSIC );
set_sound_loop( true );               // reproducir con bucle...
set_sound_loop_start( 17640 );        // ...volviendo a esta muestra (0 por defecto)
// set_sound_loop_end( n );           // ...desde esta (por defecto: la última muestra)
play_sound_in_channel( SND_MUSIC, CH_MUSIC );
```

y `Play` **copia la marca de bucle del sonido en el canal** (sobrescribiendo la del propio canal). Por eso olvidar `set_sound_loop` da un sonido que suena una vez, y por eso fijarlo *después* de que el sonido haya empezado no cambia nada para esa reproducción. La marca propia del canal, `set_channel_loop( bool )`, se puede cambiar mientras suena: `set_channel_loop( false )` en un canal en bucle hace que suene hasta el final y se detenga, una forma suave de terminar un bucle.

Los puntos de bucle son **números de muestra** contados desde el principio del sonido, ambos inclusivos, con el inicio antes del final (un bucle necesita `loop_end > loop_start`). El sentido de un inicio distinto de 0 es una introducción que suena una vez y un cuerpo que se repite: `music.wav` tiene 17.640 muestras (0,4 s) de arpegio y luego su cuerpo de 3,2 s. Leyendo la posición del canal, fotograma a fotograma, cuando la música llega al final de su sonido:

```text
frame   232    233    234    235
pos  158025  17641  18376  19111
```

La posición pasó del final del sonido al inicio del bucle, y no a 0: la introducción no vuelve a oírse. Lo que oyes en la unión es la última muestra del cuerpo seguida de la primera del cuerpo, así que un bucle solo suena limpio si el propio sonido está hecho para unirse: `make_assets.py` termina cada nota del cuerpo en cero, y una grabación de música necesita el mismo cuidado en el corte.

### Posición

`set_channel_position( n )` y `get_channel_position( c )` mueven y leen dónde está un canal, en muestras (un entero, aunque la velocidad sea fraccionaria). Las posiciones sirven para efectos como "empezar el sonido del motor en el sitio adecuado" o una barra de progreso. Un canal detenido está en 0.

## Detener, pausar y reanudar

| Función | Qué hace |
|---|---|
| `stop_channel( c )` | el canal se detiene; la posición vuelve a 0 |
| `pause_channel( c )` | el canal se pone en pausa donde está (no tiene efecto en un canal detenido) |
| `play_channel( c )` | reproduce el sonido asignado al canal; **reanuda** un canal en pausa; reinicia uno que está sonando |
| `stop_all_channels()` | detiene todos los canales |
| `pause_all_channels()` | pone en pausa todos los canales (que estén sonando) |
| `resume_all_channels()` | reanuda todos los canales en pausa |

Los estados reales, de la ejecución que puso en pausa el canal 5 en el fotograma 150, lo reanudó en el 160, y puso en pausa y reanudó todos los canales en el 170 y el 175 (la música, sonando todo el tiempo):

```text
frame      150    151    160    161    170    171    175    176
state     0x42   0x41   0x41   0x42   0x42   0x41   0x41   0x42
position 108780 108780 108780 109515 116130 116130 116130 116865
```

La posición se queda quieta mientras está en pausa y sigue desde el mismo sitio. Pausar el juego, entonces, es `pause_all_channels()` al entrar en la pantalla de pausa y `resume_all_channels()` al salir. Un fin de partida o un cambio de escena llama a `stop_all_channels()` (el `sfx_init` del gestor de sonido lo hace al principio).

## Preguntar a un canal: get_channel_state

`int get_channel_state( int channel_id )` devuelve uno de tres valores, definidos en `audio.h`:

| Constante | Valor | Significado |
|---|---|---|
| `channel_stopped` | `0x40` | no está sonando: libre, o su sonido ha terminado |
| `channel_paused` | `0x41` | en pausa, se reanudará donde estaba |
| `channel_playing` | `0x42` | sonando |

Un sonido sin bucle que llega a su final deja el canal *detenido* por sí solo, así que "¿sigue sonando mi explosión?" es `get_channel_state( CH_WORLD ) == channel_playing`. Un sonido en bucle nunca lo hace.

> [!IMPORTANT]
> `get_channel_state`, `get_channel_speed` y `get_channel_position` **seleccionan el canal por el que se les pregunta**, como efecto secundario (mira su código en `audio.h`). Si lees el estado del canal 7 y luego llamas a `set_channel_volume( 0.8 )` pensando en el canal 2, el que cambia es el canal 7. Haz siempre `select_channel( c )` justo antes de las funciones que fijan valores, como hace `sfx.h`, y nunca te fíes de que la selección haya sobrevivido a una llamada.

## Un cartucho de prueba de sonido

Una prueba de sonido es el primer programa que hay que escribir para cualquier juego: hace audibles todos los sonidos sin jugar, con el volumen y el tono exactos que usará el juego. [`soundtest.c`](examples/ch09-sound/soundtest.c) te deja elegir un sonido, darle forma, reproducirlo y observar los dieciséis canales:

| Control | Hace |
|---|---|
| ARRIBA / ABAJO | elegir el sonido |
| IZQUIERDA / DERECHA | bajar / subir la velocidad 0,1 (con autorrepetición) |
| L / R | bajar / subir el volumen 0,1 |
| A | reproducirlo, en el primer canal libre, con esa velocidad y ese volumen |
| B | detener todos los canales |
| X | pausar todos, o reanudar todos |
| Y | activar o desactivar la marca de bucle del sonido elegido |
| START | volver a velocidad 1,0 y volumen 0,5 |

El mando se lee una vez en el `Pad` del [capítulo 8](08-input.es.md#un-struct-de-entrada-leído-una-vez-por-fotograma) (`pad_pressed` para los controles de una sola vez, `pad_repeat` para las teclas que quieres mantener). Reproducir son los tres pasos que pide el modelo. Busca él mismo un canal libre (que es lo que hace `play_sound`), **para que el volumen y la velocidad se puedan fijar en ese canal antes de que empiece el sonido**:

```c
// el primer canal cuyo estado es detenido, o -1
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
            // primero el volumen y la velocidad (pertenecen al canal), luego asignar y reproducir
            select_channel( c );
            set_channel_volume( volume );
            set_channel_speed( speed );
            play_sound_in_channel( picked, c );
        }
    }
```

El bucle principal configura una vez el bucle de la música (`select_sound( SND_MUSIC )`, inicio del bucle en 17.640, bucle activado), y la pantalla lo vuelve a leer todo de la SPU: la duración del sonido elegido (el puerto `SPU_SoundLength`, para el que `audio.h` no tiene función, así que `sfx.h` tiene una de dos líneas), la velocidad y el volumen que usará la próxima A, y para cada canal su estado, su sonido asignado y su posición.

Aquí la explosión se inició a velocidad 1,2, y luego la música (sonido 3) y una segunda explosión a velocidad 1,0, con unos pocos fotogramas de separación:

![La prueba de sonido con la música en el canal 0 y una explosión en el canal 1, ambas sonando, con sus posiciones](images/ch09-soundtest-playing.png)

y diez fotogramas después, tras X (los mismos dos canales, `=` para en pausa, posiciones congeladas):

![La prueba de sonido con los dos canales en pausa](images/ch09-soundtest-paused.png)

La misma pantalla muestra el estado "detenido" como un punto, y el canal ocupado por un sonido en bucle (la música) sigue en `>` hasta que pulsas B.

## Efectos

### Efectos de un solo disparo

Un efecto (un salto, una moneda, un disparo) es un sonido corto que suena una vez cuando pasa algo. El patrón es: **detecta el evento y reproduce el sonido en ese fotograma**. El disparador es el evento, no el estado: "el jugador *pulsó* saltar" (`== 1`, [capítulo 8](08-input.es.md#mantenido-pulsado-soltado)) o "la pelota *golpeó* la pala", no "el botón está pulsado" ni "la pelota está tocando la pala". Un sonido que se inicia en cada fotograma es el fallo más común en este tema: consulta [los errores](#errores-comunes) y `held.c`.

### Variación de tono

Oír la misma muestra treinta veces en un minuto cansa, y es lo más barato de arreglar: **reprodúcela a una velocidad ligeramente distinta cada vez**. Una dispersión del 5 al 15 por ciento basta para que una explosión o un paso se sientan vivos sin convertirlos en otro sonido. Los números aleatorios son el `rand()` del [capítulo 6](06-game-loop-and-timing.es.md#números-aleatorios), convertido en un float de -1,0 a 1,0:

```c
// un número aleatorio de -1.0 a 1.0
float random_signed( void )
{
    return ( rand() % 2001 - 1000 ) / 1000.0;
}

    set_channel_speed( 1.0 + e->pitch_spread * random_signed() );
```

Con una dispersión de 0,10, las velocidades caen entre 0,90 y 1,10. La velocidad cambia la duración además del tono, así que acelerar un 10 por ciento acorta el sonido en torno a un 9 por ciento, lo que no hace daño en un efecto. (Un pitido que forma parte de la interfaz de usuario debería tener una dispersión de 0: un pitido que cambia de tono suena a error).

### Un canal para cada tipo de efecto

Si todos los efectos pasan por `play_sound`, comparten un fondo de dieciséis canales y nadie sabe cuál le toca a un sonido, ni si queda alguno. La forma de hacer el sonido **predecible** es dar a cada *tipo* de sonido un canal propio, según un plan que dejas por escrito:

| Canal | Para | Por qué |
|---|---|---|
| 0 | la interfaz de usuario (pitidos) | siempre debe oírse; nunca la interrumpe la jugabilidad |
| 1 | el jugador (saltos, disparos) | de uno en uno: un salto nuevo sustituye al anterior |
| 2 | el mundo (explosiones) | fuerte y largo; no debe cortar un salto |
| 15 | la música | siempre el último, para que los efectos puedan crecer desde el 0 hacia arriba |

Lo que se consigue:

- **Los efectos de tipos distintos nunca se cortan entre sí.** Una explosión en el canal 2 no puede interrumpir un salto en el canal 1, porque no está en el canal 1.
- **Los efectos del mismo tipo se sustituyen entre sí, que es lo que quieres.** Dos saltos seguidos no deberían ser dos voces superpuestas; uno nuevo reinicia el canal. Un sonido que deba superponerse (explosiones rápidas) necesita dos canales, lo que significa que la tabla recibe un segundo canal para él y el gestor los alterna; la tabla de este capítulo se queda con uno.
- **No se puede agotar.** Los efectos usan un puñado fijo de canales, así que el "no hay canal libre, no hay sonido" de `play_sound` no le puede pasar a la sintonía de fin de partida, y la música nunca compite con ellos.
- **Puedes pausar y mezclar por tipo.** Detener los sonidos del mundo es un `stop_channel`.

El precio es un poco de planificación, y que debes **detener el canal antes de reproducir un sonido distinto en él**, como se [mostró antes](#play_sound_in_channel). El gestor de sonido lo hace por ti.

## Música

### Repetir una pista en bucle

La música es un sonido largo con su marca de bucle activada, reproducido en un canal que nada más usa. `music.wav` dura 3,6 s y usa [puntos de bucle](#bucles-y-puntos-de-bucle) para saltarse su introducción al repetir. La pista de un juego real es más larga (de 30 a 90 segundos) y su duración es el coste: es lo más grande del cartucho ([más abajo](#lo-que-cuesta-el-sonido-rom)).

Iniciar la música, como muestra el registro (`music_start` en el gestor, de `manager.c`, fotograma 301):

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

En orden: se configura el bucle del **sonido** (sonido 3 seleccionado, bucle activado, inicio del bucle); se **detiene** el canal (comando `0x32`, para que la asignación surta efecto); su volumen se pone a 0 y la velocidad a 1; se asigna el sonido y se reproduce (`0x30`). El volumen es 0 porque la música entra con un fundido.

### Cambios de escena y fundidos

La música pertenece a las **escenas**, y el cambio de escena ([la máquina de estados del capítulo 6](06-game-loop-and-timing.es.md#una-máquina-de-estados-para-título-partida-y-fin-de-partida)) es el único sitio que la inicia y la detiene. Un inicio o una parada en seco es un chasquido; un fundido es una rampa corta del volumen del canal, un paso por fotograma, así que necesita un poco de estado: dónde está el volumen, adónde va y a qué velocidad. `music_update()` lo hace avanzar una vez por fotograma:

```c
// cambia el volumen hasta target a lo largo del número de fotogramas indicado
void music_fade_to( float target, int frames )
{
    music_target = target;
    music_step = ( target - music_volume ) / frames;
}

// una vez por fotograma: hace avanzar un fundido
void music_update( void )
{
    if( music_volume == music_target )
        return;

    music_volume += music_step;

    // ha llegado (o se ha pasado)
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

`manager.c` hace entrar la música con un fundido de 60 fotogramas (un segundo) cuando empieza la escena de juego, y la hace salir en 45 fotogramas cuando termina, con `music_fade_out` deteniendo el canal cuando el volumen llega a cero. El registro de la SPU del fundido de entrada es una escritura de `ChannelVolume` por fotograma:

```text
F301 SPU ChannelVolume = 0.01
F302 SPU ChannelVolume = 0.02
F303 SPU ChannelVolume = 0.03
...
F340 SPU ChannelVolume = 0.4
```

y el final del fundido de salida, que llega a cero (dentro del redondeo de un float) y luego detiene el canal:

```text
F444 SPU ChannelVolume = 0.0133337
F445 SPU ChannelVolume = 3.18512e-07
F446 SPU Command = 50 (0x32)
```

> [!NOTE]
> Un paso de `target - volume` dividido por el número de fotogramas llega al objetivo dentro del redondeo, nunca exactamente; por eso `music_update` comprueba "alcanzado o superado" en vez de "igual", y luego fija el objetivo exacto.

La misma pantalla con los efectos disparándose sobre la música:

![manager.c en la escena de juego: la música entrando con un fundido (47 por ciento), un salto a velocidad del 90 por ciento y una explosión al 89 por ciento, cada uno en su propio canal](images/ch09-manager.png)

Las velocidades, del 90 y el 89 por ciento, son la variación de tono; la música está en el canal 15, y los efectos en el 1 y el 2.

## Un gestor de sonido

Las piezas anteriores son un pequeño módulo, [`sfx.h`](examples/ch09-sound/sfx.h), que incluyen los juegos de los capítulos [10](10-tutorial-pong.es.md) a [12](12-tutorial-scroller.es.md) para que el código del juego nunca mencione un número de canal ni un volumen. Su núcleo es una **tabla de efectos**:

```c
// cada tipo de sonido tiene su propio canal, para que ninguno corte a otro
#define CH_UI         0       // pitidos del menú
#define CH_PLAYER     1       // saltos, disparos
#define CH_WORLD      2       // explosiones
#define CH_MUSIC      15      // la música, siempre el último canal

// los efectos del juego: el índice en la tabla de abajo
enum { FX_BLIP, FX_JUMP, FX_EXPLODE, FX_COUNT };

// un efecto: qué reproducir y cómo
typedef struct
{
    int   sound;           // SND_... de sounds.h
    int   channel;         // CH_...: dónde suena
    float volume;          // volumen del canal, de 0.0 a 8.0 (el predeterminado de la SPU es 0.5)
    float pitch_spread;    // la velocidad varía hasta esto en cada sentido (0.0 = siempre igual)
} Effect;

const Effect effects[ FX_COUNT ] =
{
    [ FX_BLIP    ] = { SND_BEEP,      CH_UI,     0.6, 0.00 },
    [ FX_JUMP    ] = { SND_JUMP,      CH_PLAYER, 0.5, 0.10 },
    [ FX_EXPLODE ] = { SND_EXPLOSION, CH_WORLD,  1.0, 0.15 },
};
```

(Una tabla con inicializadores designados en ROM: [capítulo 5](05-c-on-vircon32.es.md)). Una función reproduce cualquiera de ellos:

```c
// reproduce un efecto en su canal, reiniciándolo si ya está sonando
void sfx_play( int effect )
{
    const Effect* e = &effects[ effect ];

    // primero detener: el sonido de un canal solo se puede cambiar mientras el canal está detenido,
    // y dos efectos pueden compartir canal
    stop_channel( e->channel );

    // el volumen y la velocidad pertenecen al canal y siguen fijados desde la última vez, así que fija ambos siempre
    set_channel_volume( e->volume * sfx_volume );
    set_channel_speed( 1.0 + e->pitch_spread * random_signed() );

    play_sound_in_channel( e->sound, e->channel );
}
```

El juego dice `sfx_play( FX_JUMP )` en el momento del evento, y todo lo relativo a *cómo* suena un salto vive en una línea de la tabla: reequilibrar un juego es editar números ahí. El registro de la SPU de un `sfx_play( FX_JUMP )` (fotograma 341 de `manager.c`):

```text
F341 SPU SelectedChannel = 1 (0x1)
F341 SPU Command = 50 (0x32)
F341 SPU ChannelVolume = 0.5
F341 SPU ChannelSpeed = 0.9001
F341 SPU SelectedChannel = 1 (0x1)
F341 SPU ChannelAssignedSound = 2 (0x2)
F341 SPU Command = 48 (0x30)
```

Detener; volumen 0,5; velocidad 0,9001 (el tono de esta vez); asignar el sonido 2; reproducir. El diseño basado en la tabla deja cuatro cosas que un juego añade a medida que crece: un `FX_COUNT` que sigue la cuenta de los efectos, un volumen maestro (`sfx_volume`) para una pantalla de opciones, `music_start`/`music_fade_*` en sus cambios de escena y `pause_all_channels()` en su pantalla de pausa. Aquí el gestor es una cabecera de funciones normales; el [capítulo 14](14-multi-file-projects.es.md) muestra cómo convertirlo en una biblioteca.

## Lo que cuesta el sonido: ROM

El sonido es la mayor parte del tamaño de un cartucho. Un `.vsnd` es una cabecera de 12 bytes y **4 bytes por muestra** (16 bits para la izquierda y la derecha), a 44.100 muestras por segundo: **176.400 bytes por segundo de sonido**, mono o estéreo. Los cuatro sonidos de este capítulo, del `obj/` de la compilación:

| Archivo | Muestras | Segundos | Bytes del `.vsnd` |
|---|---|---|---|
| `beep.vsnd` | 6.615 | 0,15 | 26.472 |
| `jump.vsnd` | 11.025 | 0,25 | 44.112 |
| `explosion.vsnd` | 30.869 | 0,70 | 123.488 |
| `music.vsnd` | 158.760 | 3,60 | 635.052 |
| total | | | 829.124 |

y el cartucho de `beep.c`, que solo reproduce el pitido, ocupa 832.352 bytes (`bin/beep.v32`), de los que el programa son 3.100 bytes (`obj/beep.vbin`): el cartucho son los sonidos. Dos lecciones. Primera: **cada `#sound` va a la ROM, se use o no**: `beep.c` incluye `sounds.h`, así que lleva la música que nunca reproduce; limita las indicaciones de un programa a los sonidos que usa. Segunda: **un minuto de música son 10,6 MB**. Un cartucho puede contener hasta 256 millones de muestras (unos 97 minutos), así que el límite no es de la consola sino del tamaño de tu descarga, y las palancas habituales son los bucles cortos, repetir una frase corta en vez de grabar una larga, efectos de una fracción de segundo y un mismo sonido reutilizado a varias velocidades (una explosión a velocidad baja y otra a velocidad alta son un solo recurso).

## Música con V32SYNTH

La última sección terminó con el coste de la música grabada: 176.400 bytes por segundo. La mayor parte de la música de los juegos son unos pocos instrumentos tocando notas, y una nota es una altura, una duración y un instrumento: un puñado de bytes, no un segundo de muestras. **V32SYNTH** es un pequeño sintetizador de tonos, compartido por todos los lenguajes de las herramientas v32, que reproduce la música de esa forma. Escribes la música en un archivo de texto, un archivo **`.tone`**; el compilador lo convierte en una tabla de notas en ROM más un sonido corto en bucle por cada forma de onda; y un reproductor de unos 3 KB, llamado una vez por fotograma, toca las notas en canales de la SPU. La SPU sigue haciendo toda la mezcla: el sintetizador solo inicia sonidos y fija su volumen y su velocidad, como los programas de este capítulo, pero sesenta veces por segundo.

El ejemplo está en [`examples/ch09-sound/synth/`](examples/ch09-sound/synth/): `tune.tone`, `synth.c` y un `Makefile`. Toca una melodía de dos formas, como notas de V32SYNTH y como un `.vsnd` grabado a partir del mismo archivo, y cambia entre ellas con A, para que oigas que son iguales y veas lo que cuesta cada una.

### El archivo .tone

`tune.tone` tiene siete instrumentos, una canción en bucle de ocho compases y dos efectos de sonido:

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

Un **instrumento** es una forma de onda (senoidal, triangular, la triangular de 4 bits al estilo NES `nestri`, diente de sierra, cuadrada, dos pulsos estrechos y dos ruidos, y ocho suaves, más dulces: `epiano`, `organ`, `strings`, `reed`, `flute`, `brass`, `marimba`, `choir`) con un volumen y una envolvente: `adsr=1,8,0.6,8` sube en 1 fotograma, baja en 8 hasta el 60%, se mantiene mientras dura la nota y se desvanece en 8 fotogramas después. `vibrato`, `slide` (el bombo es una senoide que baja rápido) y `pitch` (cada nota del charles suena en `c8`, así que una línea de batería es solo un ritmo) le dan más forma. Una **canción** son hasta ocho líneas de canal en **MML**, el lenguaje de notas de los ordenadores antiguos: `c d e f g a b` son notas, `8` una corchea, `>` y `<` subir y bajar una octava, `l8` fija la duración predeterminada, `[ ... ]2` repite, y `|` es solo para leer mejor. Un **sfx** es lo mismo, tocado en sus propias voces por encima de la música. El formato completo, cada clave y cada comando MML, está en `docs/SYNTH.md` del proyecto v32cc.

### #tone y el reproductor

Una indicación trae el archivo:

```c
#tone tunes "tune.tone"
```

El compilador lee `tune.tone` (un error nombra el archivo y la línea), escribe a su lado las formas de onda que usa como `v32synth_<wave>.wav` y añade un `#sound` por cada una, pone las notas en una tabla en ROM, incluye `<v32synth.h>` y define un nombre para cada canción, efecto e instrumento: `tunes_theme`, `tunes_coin`, `tunes_jump`, `tunes_lead`, etc. Luego:

```c
int main( void )
{
    synth_play( tunes_theme );               // inicia la canción en las voces de música
    while( 1 )
    {
        select_gamepad( 0 );
        if( gamepad_button_b() == 1 ) synth_sfx( tunes_coin );   // un efecto, sobre la música
        if( gamepad_button_x() == 1 ) synth_sfx( tunes_jump );
        synth_update();                      // avanza cada voz un fotograma
        // ... dibujar ...
        end_frame();
    }
}
```

`synth_update()` es el reproductor: una vez por fotograma hace avanzar cada voz un fotograma, inicia las notas que empiezan y escribe en su canal el volumen de la envolvente y la altura (con vibrato y deslizamientos). Si te olvidas de él, no suena nada después de la primera nota. Las demás llamadas son `synth_stop(cue)`, `synth_stop_music()`, `synth_playing(cue)` y `synth_music_playing()` para el estado, `synth_volume(0..15)` para una pantalla de opciones, con `synth_volume_music`, `synth_volume_sfx` y `synth_volume_voice(voice, v)` para la música, los efectos o una sola voz (estas y las ondas suaves requieren v32cc `20261220-dev` o posterior), y `synth_note(voice, instrument, note, frames, volume)` para tocar una nota desde el código.

El reproductor se adueña de los **canales 4 a 15**: ocho voces para la música y cuatro para los efectos (un efecto toma la siguiente de las cuatro, así que los efectos se superponen como los de [un canal para cada tipo de efecto](#un-canal-para-cada-tipo-de-efecto)). Los canales 0 a 3 son tuyos, así que usa `play_sound_in_channel` en ellos; `play_sound` toma el primer canal detenido, de modo que usa primero los 0 a 3, pero cuando están ocupados toma un canal libre del sintetizador, y la siguiente nota del sintetizador en ese canal detiene tu sonido. En un programa que usa ambos, da a cada sonido grabado un canal de 0 a 3.

### La misma melodía, grabada

La gemela grabada se hace a partir del mismo archivo. `MEDIAtoVIRCON`, que convierte imágenes y WAV para el cartucho, también reproduce archivos `.tone` (e importa MIDI, más abajo):

```sh
$ MEDIAtoVIRCON -o obj/tune.wav tune.tone        # la primera canción, una pasada: 13,72 s
$ MEDIAtoVIRCON -o tune.vsnd tune.tone           # o directamente al formato del cartucho
$ MEDIAtoVIRCON --song theme --loops 2 -o long.wav tune.tone
```

La salida es el audio propio del sintetizador, muestra a muestra: el WAV es lo que haría el reproductor en la consola. `synth.c` lo carga con `#sound SND_TUNE "obj/tune.wav"` y lo repite en bucle en el canal 0 con el inicio del bucle en 0, ya que una pasada de una canción en bucle se une limpiamente con su propio principio. El `Makefile` genera primero `obj/tune.wav` y luego compila como siempre:

```sh
$ cd examples/ch09-sound/synth && make          # obj/tune.wav, luego v32cc y ./Make.sh: bin/synth.v32
```

(Sin `MEDIAtoVIRCON`, el `v32tone` de v32lua genera el mismo archivo: `make MEDIA_WAV='v32tone render tune.tone theme obj/tune.wav'`).

### Lo que cuesta cada una

Medido en este ejemplo: el cartucho solo con la melodía del sintetizador, solo con la grabación, y el tiempo de CPU por fotograma en `v32sim` (`--frame-stats`):

| | V32SYNTH | `.vsnd` grabado |
|---|---|---|
| la canción en ROM | 3.000 bytes de notas | 2.419.632 bytes (13,72 s) |
| las formas de onda | 21.600 bytes (16.400 de ellos la onda de ruido) | ninguna |
| el cartucho (`synth.c` con una o la otra) | 34.392 bytes | unos 2,42 MB |
| CPU por fotograma | unos 1.000 ciclos (el 0,4% de 250.000) | nada: la reproduce la SPU |
| cambiar el tempo, el volumen, los instrumentos | en el `.tone`, o en tiempo de ejecución | volver a grabarla |
| cómo puede sonar | chiptune y tonos suaves: las formas de onda fijas del sintetizador | cualquier cosa: voces, instrumentos reales |

La melodía del sintetizador es unas **70 veces más pequeña**, y una canción más larga solo cuesta sus notas: el doble de música son unos pocos KB más, frente a otros 2,4 MB grabados. Su precio son los 1.000 ciclos por fotograma (el texto de la pantalla del ejemplo cuesta más de diez veces eso) y el sonido: ondas cuadradas y ruido, no una orquesta. Un juego puede tener las dos cosas: el sintetizador para la música y los efectos, y una grabación para una voz o una sintonía que deba sonar real, en los canales 0 a 3.

### MIDI

La música escrita en un secuenciador puede entrar como un Standard MIDI File. `MEDIAtoVIRCON` lo convierte en un `.tone` que puedes editar:

```sh
$ MEDIAtoVIRCON song.mid                         # song.tone, canción "main", junto a song.mid
$ MEDIAtoVIRCON --grid 32 --voices 6 song.mid    # rejilla de notas más fina, como mucho 6 canales
```

Las notas se redondean a la rejilla (16 = semicorcheas), los acordes se reparten entre canales (una nota a la vez en cada uno), y cada nota recibe un instrumento inicial deducido de su programa General MIDI (el canal de batería se convierte en bombo, caja, charles y tom); abre el `.tone`, elige mejores ondas y envolventes, e inclúyelo con `#tone` como cualquier otro. `MEDIAtoVIRCON song.mid -o song.wav` permite escucharlo antes.

## Errores comunes

**Reproducir en cada fotograma en que un botón está pulsado.** El mando informa del *número de fotogramas* que lleva pulsado el botón ([capítulo 8](08-input.es.md#lo-que-devuelve-una-lectura)), así que `if( gamepad_button_a() > 0 )` es verdadero durante toda la pulsación. `held.c` lo hace a propósito, en un modo que puedes cambiar con B. Mantén A veinte fotogramas en el modo incorrecto:

![held.c en el modo incorrecto: 20 llamadas a play_sound, la última devolvió -1, los 16 canales sonando](images/ch09-held-wrong.png)

Veinte llamadas, dieciséis canales ocupados por la misma explosión, y la siguiente llamada (y cualquier otro sonido, desde cualquier otra parte del juego) recibe -1 hasta que terminan las primeras. En el modo correcto (`== 1`) la misma pulsación es una llamada y un canal:

![held.c en el modo correcto: una llamada, un canal sonando](images/ch09-held-right.png)

Para un sonido que *debe* repetirse mientras se mantiene pulsado (una ametralladora), cuenta fotogramas y reprodúcelo cada n, o usa `pad_repeat`.

**Olvidar la marca de bucle.** La música suena una vez y se detiene. El bucle es `set_sound_loop( true )` sobre el sonido **antes** de reproducir (`Play` la copia en el canal); primero `select_sound`, o fijarás el bucle del sonido que se seleccionara por última vez.

**Dar por hecho que hay un canal libre.** `play_sound` devuelve -1 cuando no lo hay, y un juego que ignora el valor devuelto pierde sonidos en silencio. Da a los sonidos importantes sus propios canales, y usa `play_sound` solo para los menores, cuya pérdida no importa.

**Reproducir un sonido distinto en un canal ocupado.** `play_sound_in_channel` sobre un canal que está sonando reinicia el sonido anterior; detén primero el canal ([más arriba](#play_sound_in_channel)).

**Fiarse del canal seleccionado.** Las funciones de lectura de `audio.h` lo cambian ([más arriba](#preguntar-a-un-canal-get_channel_state)); selecciona antes de cada función que fija valores.

**Dejar el volumen y la velocidad de la última vez.** Pertenecen al canal y se quedan ([más arriba](#un-canal-conserva-lo-que-le-diste)), así que un efecto con variación de tono seguido de uno fijo en el mismo canal hereda la variación, salvo que vuelva a fijar la velocidad.

**Iniciar la música dentro del bucle principal.** `music_start` en `update` reinicia la pista en cada fotograma; su sitio es el cambio de escena. Lo mismo vale para cualquier sonido de una sola vez: inícialo desde el *evento*, no desde el *estado*.

**Sonido durante la pausa.** La SPU sigue funcionando cuando tu juego deja de actualizar. Llama a `pause_all_channels()` al pausar y a `resume_all_channels()` al reanudar.

**Saturación.** El volumen 8,0 sobre una muestra fuerte, o dieciséis canales a 1,0 a la vez, se sale del rango de una muestra de 16 bits y distorsiona. Equilibra los efectos por debajo de 1,0 y la música más baja que los efectos, y usa el volumen global solo para el ajuste del jugador.

## Resumen

- La SPU tiene **16 canales** que reproducen **sonidos** del cartucho, a 44.100 Hz, estéreo de 16 bits; el sonido -1 es el propio de la BIOS. El sonido se genera al inicio de cada fotograma, así que los comandos se oyen a partir del siguiente.
- Un sonido se añade al cartucho con `#sound NAME "file.wav"`, y `wav2vircon` lo convierte a **4 bytes por muestra** tanto si el WAV era mono como estéreo; cada `#sound` va a la ROM.
- `play_sound( id )` toma el primer canal detenido y **lo devuelve, o -1** cuando están todos ocupados. `play_sound_in_channel( id, c )` reproduce en el canal que nombras, pero **un canal ocupado conserva su sonido anterior**: primero `stop_channel`.
- **El volumen (0,5 por defecto), la velocidad (el tono, 1,0 por defecto) y la posición pertenecen al canal** y persisten; **la marca de bucle y los puntos de bucle pertenecen al sonido** y se copian al canal al reproducir. El resultado es un volumen `global x channel`.
- `stop_channel`, `pause_channel`, `play_channel` (reanuda) y las tres funciones `_all_channels` controlan la reproducción; `get_channel_state` devuelve `0x40` detenido, `0x41` en pausa o `0x42` sonando, y **selecciona el canal como efecto secundario**.
- Efectos: dispáralos con el **evento**, varía un poco el tono con `rand` y da a cada **tipo** de efecto un canal, fijado en una tabla. Música: un sonido en bucle en su propio canal, iniciado y fundido en los cambios de escena.
- Un `sfx.h` con una tabla de efectos, `sfx_play` y funciones de música mantiene los canales y los niveles fuera del código del juego. El sonido cuesta 176.400 bytes de ROM por segundo.
- **V32SYNTH** reproduce la música como notas: `#tone NAME "file.tone"`, `synth_play`/`synth_sfx` y `synth_update()` una vez por fotograma, en los canales 4 a 15. Una canción de 13,7 s son 3 KB de notas más 22 KB de formas de onda en vez de 2,4 MB, a cambio de unos 1.000 ciclos por fotograma. `MEDIAtoVIRCON` graba un `.tone` en un WAV o un VSND e importa MIDI.

A continuación: tres juegos completos. El [capítulo 10](10-tutorial-pong.es.md) construye Pong, con un rebote, una sintonía al marcar y una pausa, sobre el gestor de este capítulo.

---

← [8. Entrada](08-input.es.md) · [Índice](README.es.md) · [10. Tutorial: Pong](10-tutorial-pong.es.md) →
