[English](01-introduction.md) | **Español** | [Français](01-introduction.fr.md)

# 1. Introducción

Este capítulo explica lo que vas a usar: la consola Vircon32, el lenguaje V32BASIC y la cadena de herramientas que convierte un archivo `.bas` en un cartucho. Aquí no hay nada que teclear; el [capítulo 2](02-installing.es.md) instala las herramientas y el [capítulo 3](03-hello-world.es.md) construye el primer cartucho.

## Contenido

- [Qué es Vircon32](#qué-es-vircon32)
- [Qué es V32BASIC](#qué-es-v32basic)
- [De un archivo .bas a un cartucho](#de-un-archivo-bas-a-un-cartucho)
- [Por qué traducir BASIC a C](#por-qué-traducir-basic-a-c)
- [Lo que V32BASIC añade a QBasic](#lo-que-v32basic-añade-a-qbasic)
- [El modelo mental de un cartucho](#el-modelo-mental-de-un-cartucho)
- [Las piezas](#las-piezas)
- [Lo que V32BASIC no hace (todavía)](#lo-que-v32basic-no-hace-todavía)

## Qué es Vircon32

Vircon32 es una consola de videojuegos de 32 bits que solo existe como especificación y como emulador. Se diseñó para ser lo bastante sencilla como para entenderla por completo: una CPU, una GPU que dibuja rectángulos de texturas, un chip de sonido que reproduce muestras, cuatro mandos y una tarjeta de memoria.

| Componente | Lo que le da a un programa |
|---|---|
| CPU | 15 millones de instrucciones por segundo, palabras de 32 bits (las direcciones de memoria cuentan palabras, no bytes), enteros y flotantes de 32 bits |
| Pantalla | 640 x 360 píxeles, redibujada 60 veces por segundo |
| GPU | dibuja regiones de texturas (hasta 256 texturas de 1024 x 1024 en un cartucho), escaladas, rotadas y mezcladas; tiene un presupuesto de píxeles por fotograma |
| SPU | 16 canales que reproducen sonidos del cartucho (hasta 1024), cada uno con su propio volumen, velocidad y bucle |
| Mandos | cuatro puertos, cada uno con cruceta, A, B, X, Y, L, R y START |
| Tarjeta de memoria | 256K palabras que conservan las partidas guardadas de un juego entre ejecuciones |
| Cartucho | un único archivo `.v32`: el programa, sus texturas y sus sonidos |

Un fotograma dura 1/60 de segundo. En ese tiempo la CPU puede hacer unos 250.000 ciclos de trabajo, que es de sobra para un juego 2D si el programa no los desperdicia. El [capítulo 6](06-game-loop-and-timing.es.md) lo mide.

## Qué es V32BASIC

**V32BASIC** es un BASIC al estilo de Microsoft QBasic 1.1, hecho para esta consola. Su traductor es el comando `V32BASIC` (en mayúsculas, como MEDIAtoVIRCON). Los listados antiguos con números de línea funcionan:

```basic
10 INPUT "What is your name"; N$
20 PRINT "Hello, "; N$
30 FOR I = 1 TO 3: PRINT I;: NEXT I
40 END
```

y también los programas estructurados con `SUB`, `FUNCTION`, `TYPE`, `SELECT CASE` y `DO ... LOOP`, que es como están escritos todos los juegos de esta serie:

```basic
SUB MovePaddle (i)
    y! = paddleY(i) + (PAD(BUP, i) - PAD(BDOWN, i)) * PADDLESPEED
    IF y! < FIELDTOP + PADDLEH \ 2 THEN y! = FIELDTOP + PADDLEH \ 2
    IF y! > FIELDBOTTOM - PADDLEH \ 2 THEN y! = FIELDBOTTOM - PADDLEH \ 2
    paddleY(i) = y!
END SUB
```

El lenguaje es el de QBasic, con los tamaños de la consola (INTEGER es de 32 bits) y sentencias para lo que tiene la consola y QBasic no tenía: texturas y sprites, mandos, sonidos del cartucho y la tarjeta de memoria.

## De un archivo .bas a un cartucho

V32BASIC no compila a código máquina por sí mismo. Traduce BASIC a C y le pasa el C a **v32cc**, el compilador de C de las v32tools. Un solo comando ejecuta toda la cadena hasta el archivo de programa:

```mermaid
flowchart LR
    bas[game.bas] -->|V32BASIC| c[game.c]
    c -->|v32cc --hosted| asm[game.asm]
    asm -->|v32as| vbin[game.vbin]
    png[sheet.png] -->|png2vircon| vtex[sheet.vtex]
    wav[laser.wav] -->|wav2vircon| vsnd[laser.vsnd]
    vbin --> pack[packrom]
    vtex --> pack
    vsnd --> pack
    xml[game.xml] --> pack
    pack --> v32[game.v32]
```

| Paso | Herramienta | Entrada | Salida |
|---|---|---|---|
| 1 | `V32BASIC` | el programa en BASIC | un archivo C: el programa y, a continuación, el entorno de ejecución de BASIC (`basrt.c`) incluido al final |
| 2 | `v32cc --hosted` | el C | ensamblador de Vircon32, enlazado con la biblioteca de C de v32cc (`malloc`, la tarjeta de memoria) |
| 3 | `v32as` | el ensamblador | el binario del programa, `.vbin` |
| 4 | `png2vircon`, `wav2vircon` | los archivos PNG y WAV que nombra el programa | texturas y sonidos |
| 5 | `packrom` | la definición del cartucho (`.xml`) y los archivos anteriores | el cartucho, `.v32` |

Con `-o game.vbin`, `V32BASIC` ejecuta él mismo los pasos 1 a 3. Con `--rom-xml=game.xml` además hace que v32cc escriba la definición del cartucho para el paso 5, y escribe un `Make.sh` y un `Make.bat` que ejecutan los cinco pasos. El [capítulo 3](03-hello-world.es.md) hace cada paso a mano una vez, y el [capítulo 4](04-the-build-pipeline.es.md) explica los scripts.

## Por qué traducir BASIC a C

Un intérprete de BASIC en la consola tendría que leer y decodificar el programa mientras se ejecuta, y cada `x = x + 1` costaría docenas de instrucciones. V32BASIC, en cambio, decide todo lo que puede antes de construir el cartucho: el tipo de cada variable, dónde vive cada array, a qué procedimiento va cada llamada. Lo que queda es C normal y corriente, que v32cc compila al mismo ensamblador que un programa en C escrito a mano.

Por eso el scroller del [capítulo 12](12-tutorial-scroller.es.md) puede ejecutar el mismo juego que la versión en C a los mismos 60 fotogramas por segundo, usando alrededor del 15% de la CPU en un fotograma medio. También significa que obtienes gratis la depuración de la cadena de herramientas de C: con `-g`, el simulador `v32sim` muestra las direcciones como `game.bas:LINE`.

También explica los pocos puntos en los que V32BASIC difiere de QBasic. Un programa en BASIC es aquí, al final, un programa en C, así que sus números son los números de la consola y sus cadenas viven en la memoria de `malloc`.

## Lo que V32BASIC añade a QBasic

| Área | Sentencias y funciones | Capítulo |
|---|---|---|
| Fotogramas | `VSYNC`, `FRAMES` | [6](06-game-loop-and-timing.es.md) |
| Gráficos | `TEXTURE("file.png")`, `SPRITEDEF`, `SPRITE`, `RGB`, `RGBA`, `DRAWTEXT` | [7](07-graphics.es.md) |
| Mandos | `PAD`, `PADPRESSED`, `PADHELD` | [8](08-input.es.md) |
| Sonido | `SOUNDFILE("file.wav")`, `PLAYSOUND`, `STOPSOUND`, `PAUSESOUND`, `RESUMESOUND`, `SOUNDVOLUME`, `SOUNDSPEED`, `SOUNDSTATE` | [9](09-sound.es.md) |
| Partidas guardadas | `SAVEDATA`, `LOADDATA`, `KILL`, `FILEEXISTS`, `CARDSTATE`, `'$SAVEID` | [13](13-data-includes-and-saves.es.md) |
| Archivos fuente | `'$INCLUDE`, `'$TITLE`, `'$VERSION` | [4](04-the-build-pipeline.es.md), [13](13-data-includes-and-saves.es.md) |
| La máquina | `PEEK`, `POKE`, `VARPTR`, `SADD`, `ASM` | [14](14-memory-and-assembly.es.md) |

## El modelo mental de un cartucho

Un programa de QBasic dibuja en una pantalla que conserva lo dibujado. Un juego de consola funciona al revés: **en cada fotograma borra la pantalla y vuelve a dibujar la imagen entera**, y luego espera al siguiente fotograma. En V32BASIC ese bucle es:

```basic
DO
    ' actualizar: leer los mandos, mover cosas, decidir qué ha pasado
    ' dibujar: CLS, y luego todo lo que hay en pantalla, de atrás hacia delante
    VSYNC                       ' mostrar la imagen y esperar al siguiente fotograma
LOOP
```

`VSYNC` es el latido. Todo lo que hace un juego ocurre entre dos de ellos, en una sexagésima de segundo. Los programas de texto normales (`PRINT`, `INPUT`) también funcionan, sin un bucle propio: V32BASIC mantiene una pantalla de texto de 80 x 24 caracteres y la muestra siempre que el programa espera.

## Las piezas

| Archivo | Quién lo escribe | Qué es |
|---|---|---|
| `game.bas` | tú | el programa |
| `*.bi` | tú | archivos de inclusión (`'$INCLUDE`), a menudo generados por un script: mapas, tablas, disposiciones de sprites |
| `assets/*.png`, `assets/*.wav` | tú o un script | imágenes y sonidos, nombrados en el programa con `TEXTURE` y `SOUNDFILE` |
| `obj/game.c` | `V32BASIC` | la traducción a C (se conserva con `-o game.c` o `--keep-c`) |
| `obj/game.asm` | `v32cc` | el ensamblador |
| `obj/game.vbin` | `v32as` | el binario del programa |
| `obj/game.xml` | `v32cc`, a petición de `--rom-xml` | la definición del cartucho para `packrom` |
| `Make.sh`, `Make.bat` | `V32BASIC`, con `--rom-xml` | los scripts de compilación |
| `bin/game.v32` | `packrom` | el cartucho |

El entorno de ejecución, `basrt.h` y `basrt.c`, viene con V32BASIC (en `lib/V32BASIC/` del código fuente, `include/V32BASIC/` de un zip publicado). Es C, se compila en cada cartucho junto con tu programa y contiene lo que BASIC necesita además de C: el formato de `PRINT`, las cadenas, la pantalla de texto, `INPUT`, `DATA` y los mensajes de error.

## Lo que V32BASIC no hace (todavía)

V32BASIC es un piloto. Estas partes de QBasic no están: archivos de acceso aleatorio y binarios, `ON ERROR`, `STATIC`, cadenas de longitud fija y campos de cadena en `TYPE`, `DRAW`, `WINDOW` y la forma gráfica de `VIEW` (las texturas y los sprites ocupan su lugar). Los archivos de texto en la tarjeta de memoria (`OPEN`, `PRINT #`), `PLAY`, `SOUND`, `PAINT`, `GET` y `PUT` sí están, desde V32BASIC `20261221-dev`. El [capítulo 5](05-basic-on-vircon32.es.md#diferencias-con-qbasic) tiene la lista completa. Ninguno de los juegos de esta serie los ha necesitado.

---

← [Índice](README.es.md) · [2. Instalación](02-installing.es.md) →
