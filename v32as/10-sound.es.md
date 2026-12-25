[English](10-sound.md) | **Español** | [Français](10-sound.fr.md)

# 10. Sonido

El sonido de Vircon32 es tan sencillo como sus gráficos y sigue el mismo patrón: un **sonido** es un recurso
del cartucho (muestras sin más, igual que una textura son píxeles sin más), y un **canal** es un reproductor al
que apuntas a un sonido y pones en marcha, con un volumen, una velocidad y un bucle opcional. Hay 16 canales, así
que pueden solaparse hasta 16 sonidos, y toda la programación de audio se reduce a un puñado de escrituras en
puertos. Este capítulo trata el modelo, cómo preparar los sonidos, cómo reproducir un efecto, cómo poner música en
bucle con una introducción, cómo repartir los 16 canales entre la música y los efectos, y cómo V32SYNTH reproduce
música escrita como notas ocupando una pequeña parte del espacio del cartucho.

La versión en Lua es el [capítulo 9 de v32lua](../v32lua/09-sound.es.md); los puertos están en la
[referencia del ensamblador](../asmref.es.md#spu). Los programas están en
[`examples/ch10-sound/`](examples/ch10-sound/): `sound.asm` (una máquina de discos: música en un canal, efectos en
los demás), `probe.asm` (registra lo que informan los puertos de la SPU mientras suenan los sonidos),
`make_assets.py` (escribe los tres archivos WAV) y `synth/` (una misma melodía reproducida como notas de V32SYNTH
y como grabación).

> [!NOTE]
> **Cómo se comprobaron las afirmaciones.** Todas las afirmaciones de este capítulo se comprobaron en v32sim
> leyendo el **estado** (`SPU_ChannelState`, `SPU_ChannelPosition`) fotograma a fotograma, y con capturas de la
> pantalla de canales de la máquina de discos. Cómo suena un sonido al oído (un volumen cómodo, un tono agradable)
> te toca juzgarlo a ti en tu propio juego.

## Contenido

- [El modelo de la SPU](#el-modelo-de-la-spu)
- [Preparar los sonidos](#preparar-los-sonidos)
- [Reproducir un efecto de sonido](#reproducir-un-efecto-de-sonido)
- [Música y bucles](#música-y-bucles)
- [Canales](#canales)
- [Música como notas: V32SYNTH](#música-como-notas-v32synth)
- [Juntándolo todo](#juntándolo-todo)

## El modelo de la SPU

El chip de sonido (SPU) tiene dos tipos de objeto, cada uno con sus propios puertos y su propio objeto
*seleccionado*, igual que la GPU tiene una textura seleccionada y una región seleccionada:

| | Sonidos | Canales |
|---|---|---|
| Cuántos | hasta **1024** en el cartucho (más el de la BIOS, número -1) | **16**, numerados de 0 a 15 |
| Qué son | los datos de audio y su configuración de bucle | un reproductor: reproduce un sonido cada vez |
| Se seleccionan con | `SPU_SelectedSound` | `SPU_SelectedChannel` |
| Puertos | `SPU_SoundLength` (solo lectura), `SPU_SoundPlayWithLoop`, `SPU_SoundLoopStart`, `SPU_SoundLoopEnd` | `SPU_ChannelState` (solo lectura), `SPU_ChannelAssignedSound`, `SPU_ChannelVolume`, `SPU_ChannelSpeed`, `SPU_ChannelLoopEnabled`, `SPU_ChannelPosition` |

Además están `SPU_GlobalVolume` (de 0 a 2, por defecto 1) y `SPU_Command`. Las muestras son de 16 bits en
**estéreo** a 44.100 Hz, así que un fotograma a 60 fps son 735 muestras y un segundo de sonido ocupa 176.400 bytes
en el cartucho. Todas las longitudes y posiciones se cuentan en **muestras**, como enteros.

Un **canal** está siempre en uno de tres estados, que se leen de `SPU_ChannelState`: **detenido**
(`SPUChannelState_Stopped`, 0x40), **en pausa** (0x41, recordando su posición) o **reproduciendo** (0x42). Las
órdenes son `SPUCommand_PlaySelectedChannel`, `PauseSelectedChannel`, `StopSelectedChannel`, y para todos los
canales a la vez `PauseAllChannels`, `ResumeAllChannels` y `StopAllChannels`
([órdenes de la SPU](../asmref.es.md#comandos-de-la-spu)). Play sobre un canal *en pausa* lo reanuda; Play sobre uno
detenido o que está reproduciendo empieza desde el principio. Un canal sin bucle se detiene solo al final de su
sonido.

Las reglas de los puertos que conviene saber (todas comprobadas con la lógica oficial):

* **Los valores fuera de rango nunca fallan.** Un volumen por encima de 8 se recorta a 8 (por debajo de 0, a 0),
  una velocidad por encima de 128 a 128, las posiciones a la longitud del sonido; un número fuera del rango válido
  para `SPU_SelectedSound`, `SPU_SelectedChannel` o `SPU_ChannelAssignedSound` se ignora (se mantiene el valor
  antiguo).
* **El volumen final es `SPU_GlobalVolume * SPU_ChannelVolume`.** El **volumen por defecto de un canal es 0.5**,
  no 1.0: un programa que nunca lo fija suena a la mitad de amplitud.
* **El volumen y la velocidad son flotantes**: `out SPU_ChannelVolume, 0.8`. La velocidad 1.0 es el tono y el
  tempo originales, 2.0 una octava más aguda y el doble de rápida, 0.5 una octava más grave y la mitad de rápida:
  el sonido se remuestrea, no hay un "tono" aparte.
* **`SPU_ChannelAssignedSound` solo cambia mientras el canal está detenido.** Escribirlo en un canal que está
  reproduciendo o en pausa no hace nada.
* **El bucle es una propiedad del *sonido*, que Play copia al canal** (consulta [Música y bucles](#música-y-bucles)),
  lo que tiene una trampa clásica.

## Preparar los sonidos

Un sonido de cartucho es un archivo `.vsnd` creado por el **wav2vircon** oficial a partir de un archivo WAV. Nunca
lo ejecutas a mano ([capítulo 5](05-build-pipeline.es.md#scripts-de-compilación-generados)); nombras el WAV en el código
fuente, como con las texturas:

```asm
%sound   SND_BLIP  "assets/blip.wav"
%sound   SND_COIN  "assets/coin.wav"
%sound   SND_THEME "assets/theme.wav"
```

`SND_BLIP` y los demás son constantes con los números de los sonidos (0, 1, 2 en el orden de las directivas). El
script de compilación generado ejecuta `wav2vircon assets/blip.wav -o obj/blip.vsnd` para cada uno. (Un sonido en
otro formato, como MP3 u Ogg, lo convierte el conversor de la comunidad
[MEDIAtoVIRCON](05-build-pipeline.es.md#otros-formatos-multimedia-mediatovircon); lo que sigue se refiere a WAV y a la
herramienta de serie).

Lo que hace el wav2vircon oficial (DevTools v26.11.05, de Javier Carracedo): carga el WAV con SDL y **lo convierte
a estéreo de 16 bits con signo a 44.100 Hz**, sea cual sea el original (el mono se duplica en ambos canales; las
demás frecuencias se remuestrean), y escribe las muestras con una pequeña cabecera. Sus opciones son `-o file` y
`-r rate` (la frecuencia de muestreo de salida; por defecto la nativa de la consola, 44.100; `-r 0` conserva la de
la entrada). Así que vale cualquier WAV que entienda SDL, pero para obtener el mejor resultado entrega lo que usa
la consola: 44,1 kHz, 16 bits.

Tres consejos prácticos sobre recursos:

* **Tamaño.** Cuatro bytes por muestra: el tema de 3 segundos de este capítulo (132.300 muestras) ocupa 529.244
  bytes, el blip de 0,1 segundos 17.684. Un cartucho puede contener hasta 256 MiB de muestras, pero una descarga
  es una descarga: mantén la música corta y **usa bucles** para alargarla.
* **Chasquidos.** Un sonido que empieza o termina en una muestra distinta de cero produce un chasquido. El
  generador `make_assets.py` aplica un fundido de entrada y de salida a cada nota, de modo que cada archivo empieza
  y termina en silencio, y la unión del bucle de abajo también es silenciosa. Edita los sonidos en un editor de
  audio con un fundido en el paso por cero, no con un corte.
* **El mono se desperdicia.** El formato es estéreo; una fuente mono se guarda dos veces.

`make_assets.py` (solo con la biblioteca estándar: `wave`, `struct`, `math`) escribe `assets/blip.wav` (onda
cuadrada de 0,1 s, 4.410 muestras), `assets/coin.wav` (0,25 s, dos tonos ascendentes, 11.025 muestras) y
`assets/theme.wav` (3 s: una introducción de 0,5 s y un cuerpo de 2,5 s pensado para repetirse, 132.300
muestras). Los tres están incluidos en el repositorio, así que no necesitas ejecutarlo.

## Reproducir un efecto de sonido

Reproducir un sonido consiste en: seleccionar un canal, asignarle el sonido, fijar el volumen y la velocidad si los
valores por defecto no son los que quieres, y enviar Play.

```asm
    out   SPU_SelectedChannel,      1               ; elige el canal 1
    out   SPU_ChannelAssignedSound, SND_COIN        ; reproducirá este sonido (el canal debe estar detenido)
    out   SPU_ChannelVolume,        1.0
    out   SPU_ChannelSpeed,         1.0
    out   SPU_Command, SPUCommand_PlaySelectedChannel
```

El canal conserva su configuración, así que un efecto que siempre suena en el mismo canal solo necesita la
asignación una vez. El sonido se reproduce **en segundo plano**: la llamada vuelve enseguida y el audio se mezcla
mientras tu juego sigue, 735 muestras por fotograma. Nada en el código espera por él.

`SPU_ChannelPosition` es el indicador. **`probe.asm`** pone en marcha cuatro canales en el fotograma 0 y registra
el estado y la posición de los primeros canales en cada fotograma. El canal 0 reproduce una vez el blip de 4.410
muestras:

```sh
$ v32as --build-scripts -o obj/probe.vbin probe.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=330 --dump=200 bin/probe.v32
```

(`--dump=200` imprime 200 palabras de RAM, una por línea; el programa escribe los estados en 0x00 + 0x20 por canal
+ fotograma, y las posiciones en 0x80 y 0xA0). Al leerlos, el canal 0:

| Fotograma | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|---|
| estado | 0x40 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x40 | 0x40 |
| posición | 0 | 735 | 1470 | 2205 | 2940 | 3675 | 0 | 0 |

El estado es *detenido* en el fotograma 0 (el registro se toma antes del Play), luego *reproduciendo* durante cinco
fotogramas, avanzando exactamente **735 muestras por fotograma**, y cuando se agotan las 4.410 muestras del sonido
en el fotograma 6 el canal **se detiene solo** y la posición vuelve a 0. Los mismos números salieron de la lógica
oficial de la consola (`v32orun`). Un efecto no necesita limpieza.

Como esto es una máquina de estados con un ritmo fijo, también puedes **preguntar si un efecto sigue sonando**
(`in R0, SPU_ChannelState`, compara con `SPUChannelState_Playing`), por ejemplo para esperar a que termine una
sintonía antes de pasar a la siguiente pantalla.

> [!NOTE]
> `hw.inc` no tiene macros para la SPU (una sugerencia para la biblioteca, ya que todos los programas que hacen
> sonido escriben esto). `sound.asm` define tres pequeñas macros locales: `SELECT_CHANNEL n`, `SPU_DO command` y
> `CHANNEL_STATE reg`, de modo que el código dice `SPU_DO SPUCommand_PlaySelectedChannel` en lugar de un `out` a
> secas.

## Música y bucles

La música es un sonido largo que se reproduce **en bucle**. El bucle se define sobre el **sonido** con tres
puertos:

```asm
    out   SPU_SelectedSound,     SND_THEME
    out   SPU_SoundLoopStart,    22050          ; muestra donde empieza la repetición
    out   SPU_SoundLoopEnd,      132299         ; la última muestra del bucle (inclusiva); por defecto, longitud - 1
    out   SPU_SoundPlayWithLoop, 1              ; cada Play de este sonido se repite en bucle
```

El tema es una introducción de 0,5 segundos (22.050 muestras) seguida de un cuerpo de 2,5 segundos. Con
`LoopStart = 22050` la introducción suena **una vez** y, cuando la reproducción llega al final, salta de vuelta a
22.050 y vuelve a tocar el cuerpo, indefinidamente. Con los valores por defecto (inicio 0), se repite el archivo
entero, introducción incluida. Los puntos de bucle no se reinician al detenerse el sonido, así que fíjalos una vez,
al arrancar (`sound.asm` lo hace, en `_main`).

> [!WARNING]
> **Play copia el indicador de bucle del sonido al canal.** `SPU_ChannelLoopEnabled` es la *copia* del canal, y
> **cada Play la sobrescribe** con el `SPU_SoundPlayWithLoop` del sonido. Así que escribir
> `SPU_ChannelLoopEnabled` **antes** de Play no hace nada (el indicador que escribiste se sustituye), y un sonido
> cuyo indicador es 0 nunca se repite. O bien fijas `SPU_SoundPlayWithLoop` en el sonido (lo mejor para la
> música), o bien escribes `SPU_ChannelLoopEnabled` **después** de Play, sobre el canal que está reproduciendo.

`probe.asm` prueba las tres variantes a la vez con un bucle de 4 fotogramas (posiciones 0..2939 del tema: 2.940
muestras son exactamente cuatro fotogramas) para que se vea la vuelta. El canal 1 tiene el indicador en el sonido;
el canal 2 escribe el indicador del canal después de Play; el canal 3 lo escribe **antes** de Play:

| Fotograma | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | ... | 31 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| posición del canal 1 (indicador en el sonido) | 0 | 735 | 1470 | 2205 | **1** | 736 | 1471 | 2206 | 2 | 737 | ... | 2212 |
| estado del canal 1 | 0x40 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | ... | 0x42 |
| estado del canal 2 (indicador fijado tras Play) | 0x40 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | ... | 0x42 |
| estado del canal 3 (indicador fijado antes de Play) | 0x40 | 0x42 | 0x42 | 0x42 | 0x42 | 0x42 | **0x40** | 0x40 | 0x40 | 0x40 | ... | 0x40 |

Los canales 1 y 2 siguen reproduciendo en el fotograma 31, mucho después de cuando habría terminado el blip de
4.410 muestras del canal 2; el canal 3, cuyo indicador se sobrescribió, **se detuvo en el fotograma 6 como el blip
normal**. La posición del canal 1 da la vuelta en el fotograma 4 (tras 2.940 muestras) y lee 1, 2, 3 ... en el
mismo punto de cada vuelta: la posición adelanta una muestra en cada vuelta (la lógica oficial da los mismos
números: `1`, `2`, `3`, `4`, `5`, `6`, `7` en los fotogramas 4, 8, 12, ...), así que el bucle es una muestra más
largo de lo que sugieren sus dos puntos. Eso es imperceptible a 44,1 kHz, y solo importa a un programa que se
sincronice con el bucle. (Es un detalle del hardware más que una función; no construyas nada sobre ello).

`sound.asm` es la aplicación: una máquina de discos con la música en el **canal 0** y el bucle fijado una vez.
Ponla en marcha, páusala, cambia su volumen y su velocidad:

```asm
_start_music:
    out   SPU_ChannelAssignedSound, SND_THEME   ; solo se acepta mientras el canal está detenido
    mov   R0, [MUSIC_VOL]
    out   SPU_ChannelVolume, R0
    mov   R0, [MUSIC_SPEED]
    out   SPU_ChannelSpeed, R0
    SPU_DO SPUCommand_PlaySelectedChannel       ; copia al canal el indicador de bucle del sonido
    ret
```

Los controles, en la parte de actualización del fotograma: **X** pone en marcha la música si el canal está
detenido y la detiene en caso contrario; **Y** pausa un canal que está reproduciendo y reanuda uno en pausa (Play
sobre un canal en pausa lo reanuda desde donde estaba); **Up/Down** cambian el volumen del canal en 0.01 por
fotograma mientras se mantienen (limitado con `fmax`/`fmin` a 0..2); **Left/Right** cambian la velocidad
(0.25..4: la música se vuelve más lenta y grave, o más rápida y aguda). El volumen y la velocidad se escriben en el
canal en cada fotograma, y funcionan *mientras suena*; `SPU_GlobalVolume` es el control maestro de todos los canales
a la vez (un "silenciar" o una opción de volumen en una pantalla de ajustes).

Dos datos útiles: **Pause** conserva la posición y **Stop** la pierde (el siguiente Play empieza desde 0, o desde
el principio de la introducción), y **StopAllChannels** es lo que hace un juego cuando sale de un nivel o se pulsa
Start en una pantalla de pausa. Pausar la música cuando el juego está en pausa es `PauseAllChannels` /
`ResumeAllChannels`, pero entonces los efectos también se pausan, que es lo que suele querer una pausa.

## Canales

Dieciséis canales son una reserva compartida. Un juego con música y una docena de efectos necesita una política, y
la más sencilla que funciona es:

1. **Reserva canales para los sonidos largos.** La música tiene un canal fijo (aquí el 0) que los efectos nunca
   tocan, para que una ráfaga de explosiones no pueda cortarla.
2. **Los efectos toman cualquier canal libre**: recorre los demás buscando uno *detenido* (la SPU te lo dice: un
   efecto de una sola vez se detiene solo) y reproduce en el primero que encuentres.
3. **Cuando están todos ocupados, roba uno**: elige uno (el más antiguo, el más bajo o simplemente por turnos) y
   sustituye su sonido. Un canal robado **se detiene primero**, porque su asignación solo cambia mientras está
   detenido.

Eso son `_alloc_channel` y `_play_fx` de `sound.asm`:

```asm
; _alloc_channel: salida R0 = un canal detenido en 1..15 si lo hay; si no, el siguiente por turnos
_alloc_channel:
    mov   R0, FIRST_FX
.scan:
    out   SPU_SelectedChannel, R0
    in    R1, SPU_ChannelState
    ieq   R1, SPUChannelState_Stopped
    jt    R1, .found                    ; uno libre: además queda seleccionado
    iadd  R0, 1
    mov   R1, R0
    ilt   R1, 16
    jt    R1, .scan
    mov   R0, [NEXT_STEAL]              ; los 15 ocupados: robar por turnos
    mov   R1, R0
    iadd  R1, 1
    imod  R1, 15
    mov   [NEXT_STEAL], R1
    iadd  R0, FIRST_FX
    out   SPU_SelectedChannel, R0
.found:
    ret

; _play_fx: R1 = sonido, R2 = velocidad (flotante).  Lo reproduce una vez en un canal libre.
_play_fx:
    call  _alloc_channel
    SPU_DO SPUCommand_StopSelectedChannel       ; un canal robado debe detenerse antes de recibir un sonido nuevo
    out   SPU_ChannelAssignedSound, R1
    out   SPU_ChannelVolume, 1.0
    out   SPU_ChannelSpeed, R2
    SPU_DO SPUCommand_PlaySelectedChannel
    ...
```

Las teclas de efectos son **A**, un blip cuya velocidad sale del RNG
([capítulo 7](07-game-loop-and-timing.es.md#números-aleatorios)) en el rango de 0,8 a 1,4, para que los sonidos repetidos
no suenen todos igual, y **B**, la moneda. La fila de dieciséis cuadrados de abajo es el estado en directo de los
canales, dibujado por el bucle que lee `SPU_ChannelState` de cada uno (gris detenido, amarillo en pausa, verde
reproduciendo). Pulsa X para poner en marcha la música y luego toca A rápidamente: los cuadrados de los blips
aparecen y desaparecen uno tras otro, y el primer cuadrado (la música) se queda en verde.

![la máquina de discos: estado y posición de la música, volumen y velocidad, y los dieciséis cuadrados de canales](images/ch10-sound.png)

```sh
$ v32as --build-scripts -o obj/sound.vbin sound.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=700 --screenshot-at=60 --screenshot-file=shot-%d.png \
         --input='X@5-7,A@20-22,A@24-26,B@28-30,Up@35-45' bin/sound.v32
```

Cosas que recordar sobre la SPU en un juego real:

* **En cada fotograma el sonido avanza solo**; no hay que "actualizar" nada desde el bucle principal. Un juego que
  se atasca (un fotograma muy largo) sigue reproduciendo las 735 muestras del fotograma.
* **No reproduzcas un sonido en cada fotograma**: Play sobre un canal que está reproduciendo lo *relanza* desde el
  principio, así que un botón mantenido que reproduce un paso en cada fotograma suena como un zumbido. Reproduce
  al pulsar, o cuando lo permita un temporizador ([capítulo 7](07-game-loop-and-timing.es.md#temporizadores-y-el-contador-de-fotogramas)).
* **Muchas copias de un mismo sonido** necesitan muchos canales, o un corte deliberado: la asignación de arriba da
  el efecto que se solapa en lugar de uno que tartamudea.
* **Comprueba el estado, no guardes un indicador de "reproduciendo"**: el canal es la referencia (se detiene solo),
  y un indicador en RAM se queda desfasado.
* **Reinicia al volver a empezar la partida**: `StopAllChannels`, y el volumen y la velocidad de cada canal que
  hayas cambiado (persisten como cualquier ajuste de la SPU).

## Música como notas: V32SYNTH

Todos los sonidos vistos hasta ahora son muestras, y las muestras cuestan 176.400 bytes de cartucho por segundo
(estéreo de 16 bits a 44,1 kHz, fuera como fuera el WAV). La mayor parte de la música de un juego son unos pocos
instrumentos tocando notas. **V32SYNTH**, un sintetizador de tonos compartido por todas las herramientas v32, la
mantiene así: un archivo de texto `.tone` contiene instrumentos y canciones escritos en MML, `%tone` lo convierte en
un banco de notas (2 palabras por nota) más un sonido corto en bucle por cada forma de onda, y un reproductor de
unas 800 palabras, llamado una vez por fotograma, pone en marcha esos sonidos en los canales 4 a 15 y escribe su
volumen (la envolvente) y su velocidad (el tono, con vibrato y glissandos) en cada fotograma. No usa nada más que
los puertos de este capítulo: una nota es Stop, asignar la onda, Play, posición, velocidad, volumen.

[`examples/ch10-sound/synth/`](examples/ch10-sound/synth/) reproduce una misma melodía de dos maneras, como notas de
V32SYNTH y como una grabación hecha a partir del mismo archivo, y A alterna entre ellas.

### El archivo .tone

`tune.tone` (acortado):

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

Un instrumento es una forma de onda (`sine`, `triangle`, `nestri`, `saw`, `square`, `pulse25`, `pulse12`, `noise`,
`pnoise`, o una de las ondas suaves `epiano`, `organ`, `strings`, `reed`, `flute`, `brass`, `marimba` y `choir`, que necesitan v32as `20261219-dev` o posterior), un volumen y una envolvente (`adsr=1,8,0.6,8`: sube en 1 fotograma, baja en 8 hasta el 60%, se mantiene,
se desvanece en 8). Una línea de canal es MML: notas `c d e f g a b`, `8` una corchea, `>` `<` una octava arriba y
abajo, `l8` la duración por defecto, `[ ... ]2` una repetición. Cada forma de onda es un sonido de P + 1 muestras en
bucle de 0 a P (P = 256 para los tonos), así que el periodo del bucle es exactamente P (otra vez la
[regla de la longitud del bucle](#música-y-bucles)), y el tono de una nota es simplemente `SPU_ChannelSpeed`. El
formato completo está en `docs/SYNTH.md` de v32as.

### %tone y las llamadas

```asm
%sound   SND_TUNE "obj/tune.wav"        ; sonido 0: las ondas de %tone se numeran a continuación

_main:
    mov   R0, _tunes_theme              ; una canción: una etiqueta del banco
    call  _synth_play
_frame:
    PRESSED R0, INP_GamepadButtonB
    jf    R0, _no_b
    mov   R0, _tunes_coin               ; un efecto, por encima de la música
    call  _synth_sfx
_no_b:
    call  _synth_update                 ; avanza cada voz un fotograma, antes del wait
    ; ... dibujar ...
    wait
    jmp   _frame

%include "../../lib/text.asm"
%tone tunes "tune.tone"                 ; el banco y el reproductor: después del código, como las bibliotecas
```

`%tone` lee el archivo (un error lo nombra junto con la línea), escribe las ondas como `v32synth_<wave>.wav` a su
lado y las añade a los sonidos del cartucho como haría `%sound`, coloca el reproductor y el banco donde está la
línea, y da una etiqueta a cada canción, efecto e instrumento: `_tunes_theme`, `_tunes_coin`, `_tunes_lead`. Las
llamadas conservan todos los registros salvo R0: `_synth_play` y `_synth_sfx` (R0 = una canción o un efecto),
`_synth_stop` (R0 = una pista, o 0 para la música), `_synth_playing`, `_synth_volume` (R0 = 0..15) y `_synth_note`
(R0 voz, R1 instrumento, R2 nota MIDI, R3 fotogramas, R4 volumen). `_synth_volume_music` y `_synth_volume_sfx` (R0 = 0..15) ajustan los dos grupos por separado, y `_synth_volume_voice` (R0 voz 1..12, R1 0..15; necesita v32as `20261220-dev` o posterior) una sola voz. El reproductor ocupa 247 palabras de RAM en
0x3F0000 (un `%define V32SYNTH_RAM` antes del `%tone` las mueve), que están a cero al encender, así que no hay nada
que preparar.

El sintetizador se adueña de los **canales 4 a 15**, y va seleccionando canales sobre la marcha: después de
cualquier llamada `_synth_*`, vuelve a seleccionar tu canal antes de tocar un puerto `SPU_Channel*`. Mantén tus
propios sonidos en los canales 0 a 3; el `_alloc_channel` de la máquina de discos, que reparte del 1 al 15,
necesitaría reducir su rango a 1..3 en un programa con un `%tone`.

### La misma melodía, grabada

`MEDIAtoVIRCON`, que convierte imágenes y WAV para el cartucho, también reproduce archivos `.tone`; su salida es
exactamente lo que genera el reproductor, muestra a muestra:

```sh
$ MEDIAtoVIRCON -o obj/tune.wav tune.tone          # la primera canción, una pasada: 13,72 s
$ MEDIAtoVIRCON -o tune.vsnd tune.tone             # o directamente a VSND
$ MEDIAtoVIRCON --song theme --loops 2 -o long.wav tune.tone
```

`synth.asm` la pone en bucle en el canal 0 con `SPU_SoundLoopStart` a 0 (una pasada de una canción en bucle enlaza
con su propio principio). El `Makefile` de la carpeta genera `obj/tune.wav` y luego ejecuta `v32as --build-scripts` y
`./Make.sh` (`make`; sin `MEDIAtoVIRCON`, `make MEDIA_WAV='v32tone render tune.tone theme obj/tune.wav'`).

Comprobado en v32sim (`--spu-trace`, convertido a audio): la salida del cartucho es la misma, muestra a muestra, ya
suene el sintetizador o la grabación, e igual que las versiones del ejemplo en v32cc, v32c++, v32lua y V32BASIC.

### Lo que cuesta cada uno

| | V32SYNTH | grabado |
|---|---|---|
| la canción | 3.000 bytes de notas | 2.419.632 bytes (13,72 s) |
| las formas de onda | 21.600 bytes (16.400 de ellos de `noise`) | ninguna |
| el cartucho, con uno u otro | 32.348 bytes | unos 2,42 MB |
| CPU por fotograma (`v32sim --frame-stats`) | unos 930 ciclos (el 0,4% de 250.000) | nada: lo reproduce la SPU |
| cambiar el tempo, los instrumentos | editar el `.tone` | volver a grabarlo |
| cómo puede sonar | chiptune y tonos suaves: las formas de onda incluidas | cualquier cosa |

Unas **75 veces más pequeño**, y una canción más larga solo añade sus notas. El precio son unos 900 ciclos por
fotograma y el propio sonido; un juego puede conservar grabaciones para lo que tenga que sonar real, en los canales
0 a 3.

### MIDI

`MEDIAtoVIRCON song.mid` escribe `song.tone` (canción `main`) a partir de un archivo MIDI estándar: las notas se
redondean a una rejilla (`--grid`, 16 = semicorcheas), los acordes se reparten entre canales (`--voices`, como
mucho 8), y el instrumento inicial sale del programa General MIDI de cada nota, con el canal de batería como bombo,
caja, charles y tom. Edítalo y luego pásalo por `%tone`.

## Juntándolo todo

Desde `examples/ch10-sound`:

```sh
$ python3 make_assets.py                  # opcional: los tres WAV están en el repositorio
$ v32as --build-scripts -o obj/sound.vbin sound.asm && ./Make.sh
$ v32sim -B StandardBios.v32 bin/sound.v32
```

En una ejecución sin ventana, como aquí, lo que tienes son los cuadrados de los canales y el contador de posición;
ejecútalo en una ventana con audio para oírlo. Cosas que probar:

* Mueve `LOOP_START` a 0 y observa (y escucha) cómo se repite la introducción; o pon el final del bucle antes de la
  última muestra con `SPU_SoundLoopEnd`.
* Haz que los efectos **tengan en cuenta la prioridad**: roba el canal con la posición más alta (el sonido más
  antiguo) en lugar de por turnos.
* Añade un **fundido de salida**: baja `SPU_ChannelVolume` un pequeño paso por fotograma y luego Stop al llegar a 0
  (el mismo patrón que `FADE_TO` en el capítulo 8).
* Reproduce un paso con un **temporizador**, cada 20 fotogramas mientras se mantiene Right (el capítulo 9 y los
  temporizadores del capítulo 7 juntos).

El capítulo de sonido cierra la mitad de la serie dedicada al *motor*. El [capítulo 11](11-tutorial-pong.es.md)
construye el primer juego completo con el bucle, los gráficos, la entrada y el sonido que ya tienes.

---

← [9. Entrada](09-input.es.md) · [Índice](README.es.md) · [11. Tutorial: Pong](11-tutorial-pong.es.md) →
