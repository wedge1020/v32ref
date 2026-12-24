[English](09-sound.md) | **Español** | [Français](09-sound.fr.md)

# 9. Sonido

El chip de sonido de la consola reproduce sonidos grabados del cartucho, hasta 16 a la vez. V32BASIC nombra un archivo WAV con `SOUNDFILE`, lo reproduce con `PLAYSOUND` y controla los 16 canales con un puñado de sentencias. La música y los efectos son archivos WAV, que es como lo hacen la mayoría de los juegos de consola; `PLAY` y `SOUND` de QBasic también están, como una sola onda cuadrada en el canal 3 (hace falta V32BASIC `20261221-dev` o posterior). El final del capítulo muestra la otra forma, [música escrita como notas](#música-como-notas-v32synth) y reproducida por V32SYNTH, a cambio de una pequeña parte del espacio del cartucho.

El ejemplo es [examples/ch09-sound/sound.bas](examples/ch09-sound/sound.bas): música en un canal propio, efectos en el canal que esté libre, y los 16 canales dibujados como casillas que se iluminan mientras suenan. Un segundo ejemplo, [examples/ch09-sound/synth/](examples/ch09-sound/synth/), toca la misma melodía como notas y como grabación.

![Una línea de controles, el volumen al 100% y dieciséis casillas numeradas del 0 al 15: la casilla 0 en verde (un efecto sonando), la casilla 15 en ámbar (la música, en pausa)](images/ch09-sound.png)

## Contenido

- [Archivos de sonido](#archivos-de-sonido)
- [Reproducir un sonido](#reproducir-un-sonido)
- [Canales](#canales)
  - [Efectos en cualquier canal libre](#efectos-en-cualquier-canal-libre)
  - [Un canal propio](#un-canal-propio)
- [Música](#música)
- [Pausar, reanudar, detener](#pausar-reanudar-detener)
- [Volumen y velocidad](#volumen-y-velocidad)
- [Qué está haciendo un canal](#qué-está-haciendo-un-canal)
- [Pequeños detalles](#pequeños-detalles)
- [Música como notas: V32SYNTH](#música-como-notas-v32synth)
- [Crear los archivos WAV](#crear-los-archivos-wav)

## Archivos de sonido

```basic
CONST SNDTHEME = SOUNDFILE("assets/theme.wav")      ' los sonidos se numeran en el orden en que se nombran:
CONST SNDSHOOT = SOUNDFILE("assets/shoot.wav")      ' 0, 1, 2
CONST SNDBOOM = SOUNDFILE("assets/boom.wav")
```

`SOUNDFILE("file.wav")` mete el sonido en el cartucho y es su número, fijado al traducir el programa, como `TEXTURE`: el primer archivo nombrado es el 0. Un cartucho puede llevar 1024 sonidos. La compilación convierte cada WAV en un `.vsnd` ([capítulo 4](04-the-build-pipeline.es.md#la-definición-del-cartucho)). El número -1 es el pitido propio de la consola, que reproduce `BEEP`.

## Reproducir un sonido

`PLAYSOUND snd[, channel][, volume][, speed][, loop]` inicia un sonido desde el principio. Todo lo que va después del sonido se puede omitir, o dejar vacío entre comas:

```basic
PLAYSOUND SNDSHOOT                          ' en un canal libre, tal como se grabó
PLAYSOUND SNDSHOOT, , .4                    ' un canal libre, al 40% de volumen
PLAYSOUND SNDTHEME, MUSIC, .7, 1, 1         ' canal 15, 70% de volumen, velocidad normal, en bucle
```

| Argumento | Por defecto | Significado |
|---|---|---|
| `channel` | el primer canal detenido | de 0 a 15; -1 es lo mismo que omitirlo |
| `volume` | 1 | 0 es silencio, 1 tal como se grabó, 2 el doble de fuerte |
| `speed` | 1 | 2 es el doble de rápido y una octava más agudo, 0.5 la mitad de rápido y una octava más grave |
| `loop` | 0 | distinto de cero: volver a empezar al final, hasta que se detenga |

`PLAYSOUND` devuelve el control enseguida; el sonido suena mientras el juego continúa.

## Canales

Un canal reproduce un sonido cada vez. Hay 16, numerados del 0 al 15.

### Efectos en cualquier canal libre

Sin canal, `PLAYSOUND` toma el primer canal que esté detenido. Los efectos cortos que pueden solaparse (disparos, explosiones) funcionan así: dos disparos seguidos suenan en dos canales, y los dos se oyen hasta el final. Si los 16 están ocupados, el sonido no se reproduce, lo que en la práctica significa que un momento ruidoso pierde un efecto que nadie habría oído.

### Un canal propio

Con un canal, el sonido suena ahí, y lo que estuviera sonando en él se detiene antes. Es la opción adecuada para:

- **La música**, que nunca debería cortarla un efecto: dale un canal y mantén los efectos fuera de él.
- **Los efectos que deberían reiniciarse en lugar de acumularse**: un golpe de pala en Pong, reproducido en su propio canal, corta el golpe anterior. Así, veinte golpes en un peloteo largo son un sonido cada vez, no veinte.

Pong le da un canal a cada tipo de efecto; Snake le da uno a "comer", otro a "girar" y uno a cada uno de los dos sucesos:

```basic
CONST CHHIT = 0, CHWALL = 1, CHSCORE = 2
...
PLAYSOUND SNDHIT, CHHIT, .7, 1 + .06 * RandomSigned!
```

## Música

La música es un WAV que suena en bucle, en un canal propio:

```basic
CONST MUSIC = 15                    ' el canal propio de la música: los efectos nunca lo toman mientras suena
PLAYSOUND SNDTHEME, MUSIC, .7, 1, 1             ' canal 15, volumen 0.7, velocidad 1, en bucle
```

Los efectos sin canal toman el primer canal *detenido*, contando desde 0, así que el canal de la música está a salvo de ellos mientras suena o está en pausa. Usar el último canal mantiene la música fuera de su camino incluso entonces. Un bucle vuelve a empezar desde la primera muestra, así que un archivo de música debería cortarse de forma que su final enlace con su principio.

## Pausar, reanudar, detener

| Sentencia | Un canal | Sin canal: los 16 |
|---|---|---|
| `PAUSESOUND [ch]` | lo deja donde está | lo deja todo en espera |
| `RESUMESOUND [ch]` | sigue desde ahí | reanuda todo lo pausado |
| `STOPSOUND [ch]` | lo detiene; vuelve a estar libre | silencio |

La pantalla de pausa de un juego pausa la música y la reanuda, en lugar de detenerla, para que siga desde la misma nota:

```basic
IF PADPRESSED(BX) THEN
    IF SOUNDSTATE(MUSIC) = 2 THEN PAUSESOUND MUSIC ELSE RESUMESOUND MUSIC
END IF
```

## Volumen y velocidad

- `SOUNDVOLUME v` fija el volumen de todo, de 0 a 2 (el ajuste de volumen de un juego). `SOUNDVOLUME v, ch` fija el de un canal, que es como se hace un fundido de la música: bájalo un poco en cada fotograma.
- `SOUNDSPEED s, ch` cambia la velocidad de un canal mientras suena: un motor que sube con la velocidad de un coche, o música que se acelera en los últimos diez segundos.

Los botones L y R del ejemplo cambian el volumen de todo en pasos del 10%:

```basic
IF PADPRESSED(BL) AND volume! > .1 THEN volume! = volume! - .1: SOUNDVOLUME volume!
IF PADPRESSED(BR) AND volume! < 2 THEN volume! = volume! + .1: SOUNDVOLUME volume!
```

## Qué está haciendo un canal

`SOUNDSTATE(ch)` vale 0 cuando el canal está detenido, 1 cuando está en pausa y 2 cuando está sonando. Un sonido que ha terminado (y no está en bucle) está detenido. El ejemplo dibuja los 16 estados como casillas:

```basic
FOR ch = 0 TO 15
    SELECT CASE SOUNDSTATE(ch)          ' 0 detenido, 1 en pausa, 2 sonando
    CASE 0: c = colStopped
    CASE 1: c = colPaused
    CASE ELSE: c = colPlaying
    END SELECT
    LINE (20 + ch * 38, 120)-(20 + ch * 38 + 32, 160), c, BF
NEXT
```

Un juego lo usa para esperar a que termine un sonido ("la fanfarria ha terminado: muestra el menú") o para no iniciar dos veces lo mismo.

## Pequeños detalles

El mismo efecto oído veinte veces suena mecánico. Reproducirlo un poco más rápido o más lento cada vez, unos pocos puntos porcentuales, hace que suene como veinte golpes distintos:

```basic
' un número aleatorio de -1 a 1
FUNCTION RandomSigned!
    RandomSigned! = RND * 2 - 1
END FUNCTION

PLAYSOUND SNDBOOM, , .6, .8 + RND * .4              ' velocidad del 80% al 120%
PLAYSOUND SNDHIT, CHHIT, .7, 1 + .06 * RandomSigned!  ' dentro de un 6%
```

Mantén los efectos por debajo de 1 (la mayoría de los juegos usan de 0.4 a 0.8), para que varios a la vez no saturen, y la música algo más baja todavía.

## Música como notas: V32SYNTH

`PLAY "o3 l8 c e g"` de QBasic tocaba música escrita como notas, en un pequeño lenguaje llamado MML. El `PLAY` de V32BASIC toca eso mismo, con una sola voz; para instrumentos y varias voces está **V32SYNTH**, un pequeño sintetizador de tonos compartido por todas las herramientas v32. Escribes la música en un archivo de texto, un archivo `.tone`, en el mismo tipo de MML; V32BASIC lo convierte en una tabla de notas dentro del cartucho más un sonido corto en bucle por cada forma de onda, y el sintetizador toca las notas en los canales 4 a 15 mientras se ejecuta tu programa. Importa porque una canción grabada cuesta mucho cartucho (la última sección tiene las cifras), y las notas casi nada.

El ejemplo es [examples/ch09-sound/synth/](examples/ch09-sound/synth/): una melodía tocada de dos maneras, como notas de V32SYNTH y como una grabación hecha a partir del mismo archivo, con A para alternar entre ellas y que puedas oír que coinciden.

### El archivo .tone

`tune.tone` (abreviado):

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

Un **instrument** es una forma de onda (`sine`, `triangle`, `nestri`, `saw`, `square`, `pulse25`, `pulse12`, `noise`, `pnoise`, y desde V32BASIC `20261219-dev` ocho más suaves, `epiano`, `organ`, `strings`, `reed`, `flute`, `brass`, `marimba` y `choir`), un volumen y una envolvente: `adsr=1,8,0.6,8` sube en 1 fotograma, baja en 8 hasta el 60%, se mantiene, y se desvanece en 8 fotogramas cuando termina la nota. Una **song** tiene hasta ocho líneas de canal tocadas a la vez, en MML como en `PLAY`: `c d e f g a b` son notas, `8` una corchea, `o5` una octava, `>` y `<` una arriba y una abajo, `l8` la duración de las notas que siguen, `[ ... ]2` una repetición. Un **sfx** es una canción corta que suena por encima de la música. El formato completo está en los documentos de V32SYNTH de las herramientas v32 (`docs/SYNTH.md` con v32cc).

### '$TONE y las sentencias SYNTH

```basic
'$TONE: 'tune.tone'
theme = TONE("theme")                   ' una canción, un efecto o un instrumento, por su nombre
SYNTHPLAY theme                         ' la canción, en las voces de la música
DO
    IF PADPRESSED(BB) THEN SYNTHSFX TONE("coin")     ' un efecto, por encima de la música
    ' ... dibujar ...
    VSYNC                               ' el sintetizador avanza una vez por fotograma
LOOP
```

`'$TONE` lee el archivo al traducir el programa (un error en él es un error que nombra el archivo `.tone` y la línea) y escribe las formas de onda como archivos WAV a su lado, que se convierten en sonidos del cartucho como cualquier `SOUNDFILE`. `TONE("name")` da una canción, un efecto o un instrumento como número. `SYNTHPLAY` inicia una canción (la que esté sonando se detiene), `SYNTHSFX` un efecto (varios se solapan), `SYNTHSTOP` detiene la música, `SYNTHPLAYING` vale -1 mientras suena, `SYNTHVOLUME` fija el volumen de 0 a 15 (`SYNTHVOLUME level, 1` solo para las voces de la música y `, 2` para los efectos; `SYNTHVOICEVOLUME voice, level` para una voz), y `SYNTHNOTE voice, instrument, note` toca una nota desde el programa. El sintetizador avanza un fotograma en cada `VSYNC` (y en `SLEEP`, `INPUT`, `END`): un bucle sin `VSYNC` deja la música congelada.

El sintetizador usa los **canales 4 a 15**. Con un `'$TONE` en el programa, `PLAYSOUND` sin canal elige entre el 0 y el 3, y `STOPSOUND`, `PAUSESOUND` y `RESUMESOUND` sin canal actúan sobre esos cuatro, así que tus sonidos y las notas del sintetizador nunca se encuentran. Un sonido que pongas tú en un canal también debería ir en el 0 a 3: el ejemplo reproduce su grabación en el canal 0.

### La misma melodía, grabada

La grabación sale del mismo archivo. `MEDIAtoVIRCON`, la herramienta que convierte imágenes y archivos WAV para el cartucho, también toca archivos `.tone`, y lo que escribe es exactamente lo que toca el sintetizador:

```sh
$ MEDIAtoVIRCON -o obj/tune.wav tune.tone          # la primera canción, una vuelta: 13,72 segundos
$ MEDIAtoVIRCON --song theme --loops 2 -o long.wav tune.tone
```

`synth.bas` la nombra con `SOUNDFILE("obj/tune.wav")` y la reproduce en bucle en el canal 0. La carpeta tiene un `Makefile` que primero crea `obj/tune.wav` y luego traduce y compila como siempre: escribe `make` ahí. (Sin `MEDIAtoVIRCON`, el `v32tone` de v32lua crea el mismo archivo: `make MEDIA_WAV='v32tone render tune.tone theme obj/tune.wav'`).

### Lo que cuesta cada uno

| | V32SYNTH | grabado |
|---|---|---|
| la canción | unos 3 KB de notas | 2.419.632 bytes (13,72 segundos) |
| las formas de onda | 21.600 bytes | ninguna |
| el cartucho, con uno u otro | 59.924 bytes | unos 2,45 MB |
| tiempo por fotograma | unos 1.200 ciclos, el 0,5% de un fotograma | ninguno: la reproduce el chip de sonido |
| cambiar el tempo o un instrumento | editar el `.tone` | volver a grabarla |
| cómo puede sonar | las formas de onda incorporadas: chiptune | cualquier cosa |

La melodía del sintetizador es unas **40 veces más pequeña**, y una canción más larga solo añade sus notas. Su precio es un poco de tiempo en cada fotograma y el propio sonido: ondas cuadradas y ruido, no una orquesta. Un juego puede tener las dos cosas: el sintetizador para la música y los efectos, y una grabación en los canales 0 a 3 para una voz o un sonido que tenga que ser real.

### Desde MIDI

La música hecha en un secuenciador puede entrar como archivo MIDI: `MEDIAtoVIRCON song.mid` escribe `song.tone` (su canción se llama `main`), con las notas redondeadas a semicorcheas (`--grid 32` para más precisión), los acordes repartidos entre canales y un instrumento inicial para cada parte. Cambia los instrumentos a tu gusto e inclúyelo con `'$TONE`.

## Crear los archivos WAV

La consola reproduce sonido de 16 bits a 44100 muestras por segundo; `wav2vircon` acepta archivos WAV en ese formato, mono o estéreo. Cualquier editor de sonido puede exportarlos. Los ejemplos generan los suyos con un breve script de Python (`make_assets.py` en [examples/pong/](examples/pong/README.es.md), [snake/](examples/snake/README.es.md) y [scroller/](examples/scroller/README.es.md)), que construye cada sonido a partir de tonos y ruido, de modo que cada sonido se puede cambiar cambiando un número. Los sonidos de este capítulo son los del scroller.

El coste del sonido para el programa es pequeño: `PLAYSOUND` son unas pocas escrituras en el chip de sonido, y el chip hace el resto. El coste para el cartucho es el tamaño: la consola guarda cada sonido como estéreo de 16 bits a 44100 muestras por segundo, 176.400 bytes por segundo aunque el WAV fuera mono, así que una pieza de música larga ocupa la mayor parte de un cartucho. Los bucles cortos son la forma de hacerlo en la consola, o las [notas](#música-como-notas-v32synth): la canción de 13,7 segundos del ejemplo de V32SYNTH ocupa 2.419.632 bytes grabada y unos 3 KB como notas.

---

← [8. Entrada](08-input.es.md) · [Índice](README.es.md) · [10. Tutorial: Pong](10-tutorial-pong.es.md) →
