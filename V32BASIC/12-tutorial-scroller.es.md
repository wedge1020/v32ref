[English](12-tutorial-scroller.md) | **Español** | [Français](12-tutorial-scroller.fr.md)

# 12. Tutorial: Scroller

El tercer juego es **Starfall**, un shooter de desplazamiento lateral: un mundo de 4.000 píxeles de ancho que pasa a su propio ritmo, una nave que vuela sobre él y dispara, platillos que zigzaguean por el cielo, tanques que avanzan por el suelo y devuelven los disparos, explosiones, dos niveles, música y una pausa. Es el programa más grande de la serie, y aquel en el que más importa cómo se organizan los datos: un mundo más ancho que la pantalla, mapas leídos desde `DATA` y reservas de registros para todo lo que aparece y desaparece.

Es el mismo juego que los scrollers en [ensamblador](../v32as/13-tutorial-scroller.es.md), [C](../v32cc/12-tutorial-scroller.es.md), [C++](../v32cxx/15-tutorial-scroller.es.md) y [Lua](../v32lua/12-tutorial-scroller.es.md). Sus reglas, números, oleadas, gráficos y sonidos están acordados en [`starfall.md`](../starfall.es.md), y la versión de V32BASIC los sigue tan de cerca que, con los mismos botones, dibuja la misma imagen que la compilación en C en cada fotograma que se ha comparado ([más abajo](#compararlo-con-la-compilación-en-c)). Las fuentes están en [examples/scroller/](examples/scroller/README.es.md).

![STARFALL en amarillo sobre el fondo estrellado, con los controles y PRESS START](images/ch12-title.png)

## Contenido

- [Cómo leer este capítulo](#cómo-leer-este-capítulo)
- [El diseño](#el-diseño)
  - [El mundo y la cámara](#el-mundo-y-la-cámara)
  - [Números enteros y SINGLE](#números-enteros-y-single)
- [Los recursos](#los-recursos)
- [Paso 1: la cámara, el fondo y el suelo](#paso-1-la-cámara-el-fondo-y-el-suelo)
  - [El mapa de tiles](#el-mapa-de-tiles)
  - [Parallax](#parallax)
  - [Dibujar solo lo que está en pantalla](#dibujar-solo-lo-que-está-en-pantalla)
- [Paso 2: la nave y sus disparos](#paso-2-la-nave-y-sus-disparos)
  - [Una nave que viaja con la cámara](#una-nave-que-viaja-con-la-cámara)
  - [Reservas de registros](#reservas-de-registros)
  - [Chocar con el suelo](#chocar-con-el-suelo)
- [Paso 3: oleadas, enemigos y reglas](#paso-3-oleadas-enemigos-y-reglas)
  - [Los niveles como DATA](#los-niveles-como-data)
  - [Cargar un nivel](#cargar-un-nivel)
  - [Drones sobre una onda senoidal](#drones-sobre-una-onda-senoidal)
  - [Tanques en el suelo](#tanques-en-el-suelo)
  - [Apuntar un disparo](#apuntar-un-disparo)
  - [Cajas que se solapan](#cajas-que-se-solapan)
  - [Daño, vidas y el final de un nivel](#daño-vidas-y-el-final-de-un-nivel)
  - [El orden de un fotograma](#el-orden-de-un-fotograma)
- [Paso 4: el juego completo](#paso-4-el-juego-completo)
  - [Música y efectos](#música-y-efectos)
  - [Pantallas y pausa](#pantallas-y-pausa)
  - [Dos niveles](#dos-niveles)
- [Compararlo con la compilación en C](#compararlo-con-la-compilación-en-c)
- [Lo que cuesta](#lo-que-cuesta)
- [Compílalo y ejecútalo](#compílalo-y-ejecútalo)
- [Ideas para ampliarlo](#ideas-para-ampliarlo)

## Cómo leer este capítulo

| Archivo | Qué es |
|---|---|
| `scroller1.bas` | paso 1: la cámara, dos capas de parallax y el suelo a partir del mapa de tiles |
| `scroller2.bas` | paso 2: la nave, sus disparos y el suelo que la golpea |
| `scroller3.bas` | paso 3: oleadas, drones, tanques, disparos enemigos, explosiones, daño, vidas, puntuación: el juego en un nivel, sin sonido ni pantallas |
| `scroller.bas` | el juego terminado: música y efectos, el título, la pausa, el nivel 2 y la pantalla final |
| `assets/layout.bi` | generado por `make_assets.py`: el tamaño del mapa, las dos texturas y un sprite para cada imagen |
| `assets/terrain1.bi`, `terrain2.bi` | generados por `make_assets.py`: los dos mapas, como `DATA` |
| `make_assets.py` | genera las imágenes, los sonidos y los tres archivos `.bi` |

Los pasos se han recortado del programa terminado, procedimiento a procedimiento, así que un procedimiento se lee igual en todos los pasos que lo incluyen. Compila un paso como cualquier otro programa:

```sh
$ cd examples/scroller
$ V32BASIC scroller2.bas -o obj/scroller2.vbin --rom-xml=obj/scroller2.xml && ./Make.sh
```

## El diseño

### El mundo y la cámara

El mundo es un mapa de 100 x 9 tiles de 40 x 40 píxeles: 4.000 x 360. La pantalla muestra 640 de ellos. Cuáles 640 lo dice un solo número, la **cámara**: la x del mundo del borde izquierdo de la pantalla. Todo en el juego tiene una posición en el mundo, y se dibuja en su x del mundo menos la cámara:

```basic
' un sprite del mundo, en la posición del mundo (x, y); un enemigo es rojo mientras parpadea
SUB PutWorld (n, x AS SINGLE, y AS SINGLE, flash)
    IF flash > 0 THEN
        SPRITE n, (FIX(x - camera), FIX(y)), , , , colHit
    ELSE
        SPRITE n, (FIX(x - camera), FIX(y))
    END IF
END SUB
```

La cámara avanza hacia la derecha a la velocidad del nivel, 1,5 píxeles por fotograma en el nivel 1 y 2 en el nivel 2, y se detiene en 3.360, donde la pantalla muestra los últimos 640 píxeles del mundo. La pantalla en sí no se desplaza: mover la cámara *es* el desplazamiento.

### Números enteros y SINGLE

El programa empieza con `DEFINT A-Z`, como Snake, así que los contadores, índices, temporizadores y el mapa son números enteros. Todo lo que se mueve por fracciones de píxel se declara `AS SINGLE`: la cámara, las posiciones y velocidades de los registros y los parámetros que los reciben. Cuando una posición se convierte en un píxel o en un tile, pasa por `FIX`, que descarta la parte fraccionaria igual que el `(int)` de C. `x \ TILE` a secas primero *redondearía* x a un número entero, y un punto en 39,6 caería en el tile siguiente ([capítulo 5](05-basic-on-vircon32.es.md#aritmética-y-redondeo)). Ese único detalle decide si un disparo choca con el suelo en el mismo fotograma que en las demás compilaciones.

## Los recursos

`make_assets.py` dibuja las imágenes y genera los sonidos, y además escribe tres archivos de inclusión, para que el BASIC nunca tenga que saber dónde está una imagen dentro de su hoja:

- `assets/sheet.png`, 256 x 160: los tres tiles de terreno, los tres fotogramas de la llama de la nave, dos fotogramas de un dron y dos de un tanque, los dos disparos, cinco fotogramas de una explosión y el icono de vida.
- `assets/backdrop.png`, 640 x 500: el cielo estrellado (640 x 360) sobre una franja de montañas (640 x 140).
- `theme.wav`, `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav`.
- `assets/layout.bi`: el tamaño del mapa, las texturas y un `SPRITEDEF` para cada imagen.
- `assets/terrain1.bi` y `terrain2.bi`: los mapas.

`layout.bi` empieza así:

```basic
CONST MAPROWS = 9, MAPCOLS = 100     ' todos los mapas: filas y columnas de tiles
CONST TILE = 40                       ' un tile mide 40 x 40 píxeles

CONST SHEET = TEXTURE("assets/sheet.png")         ' tiles de terreno, nave, enemigos, disparos, explosión
CONST BACKDROP = TEXTURE("assets/backdrop.png")   ' las estrellas (640 x 360) sobre las montañas (640 x 140)

CONST RGRASS = 1
CONST RDIRT = 2
CONST RROCK = 3
CONST RSHIP0 = 4
...
SPRITEDEF RGRASS, SHEET, (0, 0)-(39, 39), (0, 0)
SPRITEDEF RDIRT, SHEET, (40, 0)-(79, 39), (0, 0)
SPRITEDEF RROCK, SHEET, (80, 0)-(119, 39), (0, 0)
SPRITEDEF RSHIP0, SHEET, (0, 40)-(39, 63), (20, 12)
...
SPRITEDEF BSTARS, BACKDROP, (0, 0)-(639, 359), (0, 0)
SPRITEDEF BMOUNTAINS, BACKDROP, (0, 360)-(639, 499), (0, 0)
```

Los números de sprite del 1 al 18 son los números de región de las demás compilaciones, así que un número significa la misma imagen en todos los lenguajes. Los tiles se colocan por su esquina superior izquierda; todo lo demás, por su centro. Todos los programas lo incluyen cerca del principio:

```basic
'$INCLUDE: 'assets/layout.bi'
```

`'$INCLUDE` pega un archivo en el lugar donde aparece ([capítulo 13](13-data-includes-and-saves.es.md#archivos-de-inclusión)). Su ruta es relativa al archivo que lo incluye, y las rutas de `TEXTURE` que contiene son relativas al programa principal, que aquí está en la misma carpeta. Un archivo generado tiene dos ventajas frente a escribir los números a mano: no pueden discrepar de la imagen, y cambiar los gráficos consiste en volver a ejecutar el script.

## Paso 1: la cámara, el fondo y el suelo

[scroller1.bas](examples/scroller/scroller1.bas) mueve la cámara a lo largo del nivel 1 y dibuja el fondo y el suelo; al llegar al final del mundo vuelve a empezar.

![El cielo nocturno con una gran luna morada, montañas bajas en el horizonte, hierba abajo, un techo de roca gris arriba a la derecha y CAMERA 0675 en la esquina](images/ch12-step1.png)

```basic
LoadMap
DO
    camera = camera + SCROLLSPEED
    IF camera >= CAMERAEND THEN camera = 0
    CLS
    DrawBackdrop camera
    DrawGround
    DRAWTEXT (10, 6), "CAMERA " + RIGHT$("000" + LTRIM$(STR$(FIX(camera))), 4)
    VSYNC
LOOP
```

### El mapa de tiles

(Un mapa dibujado en Tiled también se puede leer directamente, con [`TILEMAP`](13-data-includes-and-saves.es.md#mapas-de-tiles-desde-tiled).) Un mapa se escribe como texto, una cadena por fila de tiles y un carácter por tile, para poder leerlo y editarlo a ojo. `terrain1.bi` lo guarda como `DATA` bajo una etiqueta:

```basic
Terrain1:
DATA ".........................RRRRRRRRRRRRRRRRRRRRRRRRR.....RRRR.....RR.......RRRRRR....................."
DATA "............................RR......................................................................"
...
DATA "............=..=.....................============..................................................."
DATA "..........==#==#=............========############=.............================.......=......==....."
...
```

`.` es vacío, `=` hierba (la parte de arriba del suelo), `#` tierra y `R` roca, el techo. El juego no lee estas cadenas mientras se juega: las convierte una sola vez en una cuadrícula de códigos de tile, `tiles(row, col)`. El código de un tile es el número de su sprite, `RGRASS`, `RDIRT` o `RROCK`, y 0 para vacío, así que dibujar un tile es `SPRITE tiles(row, col)` y preguntar si un tile es sólido es preguntar si su código no es 0:

```basic
' ¿está el punto del mundo (x, y) dentro de un tile no vacío? Fuera del mapa nada es sólido. FIX
' trunca como el (int) de C; \ a secas redondearía x primero
FUNCTION Solid (x AS SINGLE, y AS SINGLE)
    col = FIX(x) \ TILE
    row = FIX(y) \ TILE
    IF col >= 0 AND col < MAPCOLS AND row >= 0 AND row < MAPROWS THEN Solid = tiles(row, col) <> 0
END FUNCTION
```

La misma pasada calcula también la parte superior del suelo en cada columna, `groundTop(col)`, que los tanques necesitan en cada fotograma. Cómo se convierten las cadenas en la cuadrícula se explica en [Cargar un nivel](#cargar-un-nivel).

### Parallax

El fondo son dos imágenes tan anchas como la pantalla: las estrellas, lejanas, y las montañas, más cercanas. Cada una se desliza hacia la izquierda una fracción del movimiento de la cámara, las estrellas una décima parte y las montañas algo más de un tercio, y la diferencia de velocidad es lo que las hace parecer lejanas:

```basic
CONST STARSFACTOR! = .1             ' del movimiento de la cámara: lejos
CONST MOUNTAINSFACTOR! = .35        ' más cerca

' una imagen del fondo, desplazada a la izquierda según su parte de la cámara. La imagen mide 640 de
' ancho y se repite: cuando el desplazamiento es mayor que 0, una segunda copia rellena el hueco a la derecha
SUB DrawLayer (n, top, factor AS SINGLE, cam AS SINGLE)
    offset = FIX(cam * factor) MOD LAYERW       ' 0 .. 639
    SPRITE n, (-offset, top)
    IF offset > 0 THEN SPRITE n, (LAYERW - offset, top)
END SUB
```

Cada capa se repite cada 640 píxeles. Desplazada `offset` píxeles a la izquierda, la imagen deja un hueco de `offset` píxeles a la derecha, que rellena una segunda copia. Dos dibujos por capa, esté donde esté la cámara.

### Dibujar solo lo que está en pantalla

El mapa tiene 900 tiles; la pantalla muestra 16 columnas, 17 cuando la cámara está entre dos columnas. `DrawGround` calcula qué columnas son y dibuja solo esas, saltándose los tiles vacíos:

```basic
SUB DrawGround
    camX = FIX(camera)
    first = camX \ TILE
    last = first + 640 \ TILE                   ' 16 columnas más allá: 17 cubren la pantalla con cualquier desplazamiento
    IF last >= MAPCOLS THEN last = MAPCOLS - 1
    FOR row = 0 TO MAPROWS - 1
        y = row * TILE
        FOR col = first TO last
            t = tiles(row, col)
            IF t THEN SPRITE t, (col * TILE - camX, y)      ' el código del tile es su sprite
        NEXT
    NEXT
END SUB
```

La cámara se convierte en un número entero una sola vez, así que cada tile se dibuja en un píxel entero y los tiles nunca titilan unos contra otros.

## Paso 2: la nave y sus disparos

[scroller2.bas](examples/scroller/scroller2.bas) añade la nave, que se pilota con la cruceta, y sus disparos, que salen mientras se mantiene A. El suelo y el techo la devuelven a su posición de partida.

![La nave a baja altura sobre la hierba, disparando una ráfaga de disparos amarillos; la ráfaga se curva hacia arriba donde la nave subió mientras disparaba](images/ch12-step2.png)

### Una nave que viaja con la cámara

La nave tiene una posición en el mundo como todo lo demás, pero el jugador la piensa como una posición en la pantalla. Así que en cada fotograma primero se mueve con la cámara, después según la cruceta, y luego se mantiene dentro de la pantalla:

```basic
SUB ShipUpdate
    dx = PAD(BLEFT) - PAD(BRIGHT)           ' PAD vale -1 con un botón pulsado: izquierda da -1, derecha 1
    dy = PAD(BUP) - PAD(BDOWN)
    ship.x = ship.x + scroll + dx * SHIPSPEED       ' viaja con la cámara y se mueve sobre ella
    ship.y = ship.y + dy * SHIPSPEED

    IF ship.x < camera + SHIPMARGINX THEN ship.x = camera + SHIPMARGINX
    IF ship.x > camera + 640 - SHIPMARGINX THEN ship.x = camera + 640 - SHIPMARGINX
    IF ship.y < SHIPMINY THEN ship.y = SHIPMINY
    IF ship.y > SHIPMAXY THEN ship.y = SHIPMAXY

    ship.anim = (ship.anim + 1) MOD (SHIPFRAMES * SHIPFRAMETICKS)

    IF ship.cooldown > 0 THEN ship.cooldown = ship.cooldown - 1
    IF PAD(BA) AND ship.cooldown = 0 THEN
        ShotFire ship.x + SHIPMUZZLEX, ship.y
        ship.cooldown = SHIPCOOLDOWN
    END IF

    IF ship.protection > 0 THEN ship.protection = ship.protection - 1
END SUB
```

`dx` y `dy` son números enteros, -1, 0 o 1, y `ship.x` es SINGLE, así que la suma se calcula en SINGLE. Un disparo cada 7 fotogramas mientras se mantiene A: el tiempo de recarga es un contador, como todos los temporizadores del juego. `anim` recorre en círculo los doce fotogramas de la llama, tres imágenes de cuatro fotogramas cada una; la imagen es `RSHIP0 + ship.anim \ SHIPFRAMETICKS`.

### Reservas de registros

Un disparo aparece, vuela un segundo y desaparece. Puede haber veinte a la vez, o ninguno. La forma en que un juego guarda estas cosas en una máquina pequeña es una **reserva** (*pool*): un array de registros, lo bastante grande para el máximo que pueda haber, cada uno con un indicador `alive`. Disparar busca una casilla libre; un disparo que sale de la pantalla libera la suya:

```basic
' uno de los disparos del jugador: vuela hacia la derecha
TYPE ShotT
    alive AS INTEGER                ' una casilla con 0 está libre
    x AS SINGLE
    y AS SINGLE
END TYPE

DIM SHARED shots(MAXSHOTS - 1) AS ShotT

' lanza uno de los disparos del jugador desde (x, y); con todas las casillas ocupadas no hace nada
SUB ShotFire (x AS SINGLE, y AS SINGLE)
    FOR i = 0 TO MAXSHOTS - 1
        IF NOT shots(i).alive THEN
            shots(i).alive = -1
            shots(i).x = x
            shots(i).y = y
            EXIT SUB
        END IF
    NEXT
END SUB

' mueve cada disparo; uno que ha salido de la pantalla por la derecha, o está dentro del suelo, desaparece
SUB ShotsUpdate
    FOR i = 0 TO MAXSHOTS - 1
        IF shots(i).alive THEN
            shots(i).x = shots(i).x + SHOTSPEED + scroll
            IF shots(i).x > camera + 640 + 20 THEN
                shots(i).alive = 0
            ELSEIF Solid(shots(i).x, shots(i).y) THEN
                shots(i).alive = 0
            END IF
        END IF
    NEXT
END SUB
```

¿Por qué no crearlos y destruirlos? Porque no hay nada que ganar y mucho que perder. La memoria de una reserva está toda ahí desde el principio, así que nada puede agotarse a mitad de un nivel; nunca se libera nada, así que nada se fragmenta nunca; y una reserva llena tiene un significado simple y visible: el disparo número 25 no sale. V32BASIC no tiene recolector de basura que recoja lo que dejan las cosas de vida corta ([capítulo 5](05-basic-on-vircon32.es.md#cadenas-sin-recolector-de-basura)), y con reservas el juego nunca lo necesita. Cada tipo de cosa en Starfall es una reserva: 24 disparos, 12 drones, 6 tanques, 12 disparos enemigos, 12 explosiones.

A los campos de un registro se accede con un punto, `shots(i).x`, y un array entero de registros se declara con `AS` ([capítulo 5](05-basic-on-vircon32.es.md#registros)). Cada tipo tiene su propio `TYPE`, así que un tanque tiene un `reload` y un dron un `phase`, y ninguno lleva el del otro.

### Chocar con el suelo

Para el suelo, la nave no es una caja: es un dardo. Se comprueban cinco puntos de su contorno: la punta, las dos esquinas traseras y el centro de sus lados superior e inferior:

```basic
FUNCTION ShipInTerrain
    x! = ship.x
    y! = ship.y
    ShipInTerrain = Solid(x! + 18, y!) OR Solid(x! - 18, y! - 8) OR Solid(x! - 18, y! + 8) OR Solid(x!, y! + 11) OR Solid(x!, y! - 11)
END FUNCTION
```

En el paso 2, un choque solo devuelve la nave al principio, protegida durante dos segundos y parpadeando: `DrawShip` se salta uno de cada dos grupos de cuatro fotogramas mientras `protection` va bajando.

## Paso 3: oleadas, enemigos y reglas

[scroller3.bas](examples/scroller/scroller3.bas) es el juego en un nivel, sin sonido ni pantallas: oleadas de enemigos, explosiones, daño, tres vidas, una puntuación y el HUD. Un nivel perdido o superado vuelve a empezar.

![La nave disparando una ráfaga, una explosión donde había un dron, dos tanques en el suelo, la puntuación 002100 y un icono de vida](images/ch12-step3.png)

### Los niveles como DATA

Un nivel es su nombre, su velocidad de desplazamiento y una tabla de **oleadas**: en qué x aparece una oleada, si es de drones o de tanques, cuántos, a qué altura (solo drones: un tanque está sobre el suelo) y a qué distancia entre sí. Todo ello es `DATA`, una oleada por cada grupo de cinco números, terminado en -1:

```basic
' cada nivel: su nombre y velocidad de desplazamiento, luego sus oleadas como x, tipo, cantidad, y,
' separación (la y de un tanque no se usa: está sobre el suelo), y luego -1
Level1:
DATA "SECTOR 1", 1.5
DATA 700, 0, 4, 150, 50,    1000, 0, 3, 120, 60,    1150, 1, 1, 0, 0
DATA 1400, 0, 5, 180, 45,   1700, 1, 1, 0, 0,       1800, 0, 4, 130, 55
...
DATA 3400, 1, 2, 0, 160
DATA -1
```

Estos son los números de `starfall.md`, escritos una sola vez. Hacer el juego más difícil consiste en editar esta tabla; nada en el código sabe cuántas oleadas hay.

La tabla está ordenada por x, así que para lanzarlas basta con vigilar la siguiente oleada. Una oleada se lanza cuando el borde derecho de la pantalla llega a 60 píxeles de ella, para que sus enemigos entren volando desde fuera de la pantalla:

```basic
' lanza cada oleada que toca: la tabla está ordenada, así que solo hay que preguntar por la siguiente
SUB WavesUpdate
    DO WHILE waveX(nextWave) >= 0
        IF camera + 640 + WAVELEAD < waveX(nextWave) THEN EXIT DO
        Launch nextWave
        nextWave = nextWave + 1
    LOOP
END SUB
```

### Cargar un nivel

`LoadLevel` lee la tabla de un nivel y su mapa. `RESTORE` con una etiqueta lleva el puntero de `DATA` a esa etiqueta, así que el orden en que se escribieron los niveles y los mapas no importa:

```basic
SUB LoadLevel (n)
    IF n = 1 THEN RESTORE Level1 ELSE RESTORE Level2
    READ levelName$, scroll
    i = 0
    DO
        READ waveX(i)
        IF waveX(i) < 0 THEN EXIT DO
        READ waveKind(i), waveCount(i), waveY(i), waveGap(i)
        i = i + 1
    LOOP

    IF n = 1 THEN RESTORE Terrain1 ELSE RESTORE Terrain2
    FOR row = 0 TO MAPROWS - 1
        READ line$
        FOR col = 0 TO MAPCOLS - 1
            SELECT CASE ASC(line$, col + 1)
            CASE 61                         ' =
                tiles(row, col) = RGRASS
            CASE 35                         ' #
                tiles(row, col) = RDIRT
            CASE 82                         ' R
                tiles(row, col) = RROCK
            CASE ELSE
                tiles(row, col) = 0
            END SELECT
        NEXT
    NEXT
    FOR col = 0 TO MAPCOLS - 1
        groundTop(col) = MAPROWS * TILE         ' sin hierba: el fondo del mundo
        FOR row = MAPROWS - 1 TO 0 STEP -1      ' la primera hierba desde arriba es la última que se encuentra
            IF tiles(row, col) = RGRASS THEN groundTop(col) = row * TILE
        NEXT
    NEXT
END SUB
```

`ASC(line$, col + 1)` lee el código de un carácter de la fila. La forma habitual, `ASC(MID$(line$, col + 1, 1))`, crea una cadena nueva de un carácter para cada tile y luego la lee; 900 tiles así cuestan unos 395.000 ciclos, más que un fotograma entero (250.000), y el juego daría un tirón de un fotograma al empezar un nivel. `ASC` con una posición lee el carácter donde está, y la carga cabe en el fotograma ([Lo que cuesta](#lo-que-cuesta)). Los códigos se escriben como números porque `SELECT CASE` compara números enteros más deprisa; el comentario dice qué carácter es cada uno.

`groundTop` se calcula de abajo arriba, así que el valor que queda es la hierba más alta de la columna.

### Drones sobre una onda senoidal

Un dron vuela hacia la izquierda a 1,2 píxeles por fotograma y sube y baja siguiendo una onda senoidal alrededor de la altura a la que se lanzó:

```basic
SUB DronesUpdate
    FOR i = 0 TO MAXDRONES - 1
        IF drones(i).alive THEN
            IF drones(i).flash > 0 THEN drones(i).flash = drones(i).flash - 1
            drones(i).phase = drones(i).phase + DRONEPHASESTEP     ' antes de usarla
            drones(i).x = drones(i).x - DRONESPEED
            drones(i).y = drones(i).baseY + DRONEAMPLITUDE * SIN(drones(i).phase)
            drones(i).anim = (drones(i).anim + 1) MOD (DRONEFRAMES * DRONEFRAMETICKS)
            IF drones(i).x < camera - 40 THEN drones(i).alive = 0
        END IF
    NEXT
END SUB
```

La fase parte de la x del dron (`x * DRONEPHASESKEW` en `DroneSpawn`), así que los drones de una oleada, lanzados a 50 píxeles unos de otros, van desfasados entre sí y la oleada parece una serpiente en lugar de una fila en marcha.

### Tanques en el suelo

Un tanque avanza despacio hacia la izquierda, y en cada fotograma su altura se fija a partir del suelo que tiene debajo, así que sube y baja con el mapa:

```basic
            tanks(i).x = tanks(i).x - TANKSPEED
            tanks(i).y = GroundAt(tanks(i).x) - TANKHALFH  ' sobre el suelo, en cada fotograma
```

Para eso sirve `groundTop`: una consulta a un array por tanque y fotograma, en lugar de una búsqueda columna abajo.

### Apuntar un disparo

Un tanque dispara a la nave cuando ha recargado, está en pantalla y la nave está al menos 100 píxeles por delante de él. El disparo vuela en línea recta hacia donde estaba la nave, a 2,5 píxeles por fotograma sea cual sea la distancia. La dirección es la diferencia entre las dos posiciones; dividirla entre su longitud hace que mida 1 píxel, y multiplicarla por la velocidad la convierte en la velocidad vectorial:

```basic
' dispara un disparo enemigo desde (x, y) en la dirección (dx, dy), que no tiene por qué medir 1
SUB EnemyFire (x AS SINGLE, y AS SINGLE, dx AS SINGLE, dy AS SINGLE)
    length! = SQR(dx * dx + dy * dy)
    IF length! = 0 THEN EXIT SUB
    FOR i = 0 TO MAXENEMYSHOTS - 1
        IF NOT eshots(i).alive THEN
            eshots(i).alive = -1
            eshots(i).x = x
            eshots(i).y = y
            eshots(i).vx = dx / length! * ENEMYSHOTSPEED
            eshots(i).vy = dy / length! * ENEMYSHOTSPEED
            EXIT SUB
        END IF
    NEXT
END SUB
```

### Cajas que se solapan

Todos los impactos del juego, salvo los del suelo, son dos cajas colocadas por su centro, como en Pong: se solapan cuando los centros están más cerca que la suma de los dos semitamaños, en horizontal y en vertical.

```basic
' ¿se solapan dos cajas de colisión? Dos centros, y las sumas de los dos semitamaños
FUNCTION Overlap (ax AS SINGLE, ay AS SINGLE, bx AS SINGLE, by AS SINGLE, halfW, halfH)
    Overlap = ABS(ax - bx) < halfW AND ABS(ay - by) < halfH
END FUNCTION
```

Un disparo se comprueba contra cada dron y tanque vivo; el primero con el que se solapa recibe un punto de daño y el disparo se gasta:

```basic
SUB ShotCollide (s)
    x! = shots(s).x
    y! = shots(s).y
    FOR i = 0 TO MAXDRONES - 1
        IF drones(i).alive THEN
            IF Overlap(x!, y!, drones(i).x, drones(i).y, SHOTHALFW + DRONEHALFW, SHOTHALFH + DRONEHALFH) THEN
                DroneHit i, 1
                shots(s).alive = 0
                EXIT SUB
            END IF
        END IF
    NEXT
    ...
END SUB
```

Los dos `IF` están anidados a propósito. `Overlap` lee la posición del dron, y no tiene sentido leer la de una casilla libre; el `IF` exterior se salta la llamada en cada casilla libre, que son la mayoría.

### Daño, vidas y el final de un nivel

Un dron aguanta dos impactos y un tanque cinco. Un impacto pone al enemigo en rojo durante cuatro fotogramas; el último libera su casilla, inicia una explosión y suma su puntuación:

```basic
SUB DroneHit (i, damage)
    drones(i).hp = drones(i).hp - damage
    drones(i).flash = HITFLASH
    IF drones(i).hp <= 0 THEN
        drones(i).alive = 0
        Explode drones(i).x, drones(i).y
        score = score + DRONESCORE
    END IF
END SUB
```

Si la nave choca con un enemigo, le hace cinco puntos de daño, lo que destruye a cualquiera de los dos tipos, y la nave pierde una vida. Una nave alcanzada explota y vuelve a empezar protegida, salvo que fuera su última vida:

```basic
SUB ShipHit
    IF NOT ship.alive OR ship.protection > 0 THEN EXIT SUB
    Explode ship.x, ship.y
    Effect FXHURT
    lives = lives - 1
    IF lives <= 0 THEN
        ship.alive = 0
        levelPhase = PHLOST
        endTimer = LOSTFRAMES
    ELSE
        ShipSpawn                           ' de vuelta a la posición inicial, protegida un rato
    END IF
END SUB
```

Un nivel se **supera** cuando la cámara llega al final del mundo, y se **pierde** con la última vida. En ambos casos sigue unos segundos, 3 tras superarlo y 2,5 tras perderlo, mientras terminan las explosiones, y solo entonces el juego pasa a lo siguiente. `levelPhase` indica cuál de los dos, y `endTimer` cuenta los segundos.

### El orden de un fotograma

Las reglas de `starfall.md` dicen en qué orden ocurren las cosas en un fotograma, porque el orden decide los casos ajustados: ¿un disparo que alcanza a un dron en el mismo fotograma en que el dron sale de la pantalla lo golpea? Todas las compilaciones lo hacen en este orden:

```basic
' un fotograma del nivel, en el orden de las reglas: temporizador, cámara, oleadas, móviles, colisiones
SUB WorldUpdate
    IF levelPhase <> PHPLAYING AND endTimer > 0 THEN endTimer = endTimer - 1
    CameraUpdate
    WavesUpdate
    IF ship.alive THEN ShipUpdate
    TanksUpdate
    DronesUpdate
    ShotsUpdate
    EnemyShotsUpdate
    BlastsUpdate
    WorldCollide
END SUB
```

y dibujan de atrás hacia delante: el fondo, el suelo, los tanques, los drones, los disparos, los disparos enemigos, las explosiones, la nave y el HUD.

## Paso 4: el juego completo

[scroller.bas](examples/scroller/scroller.bas), unas 880 líneas, añade el sonido, las pantallas de título y final, la pausa y el segundo nivel.

![El nivel 1 en juego: un dron explotando, un dron y un tanque, roca colgando del techo, la puntuación 000600 y dos vidas](images/ch12-play.png)

### Música y efectos

La música suena en bucle en el canal 15, un canal propio, así que los efectos nunca la cortan; los efectos usan cualquier canal libre, y simplemente no se oyen cuando todos los demás están ocupados ([capítulo 9](09-sound.es.md#efectos-en-cualquier-canal-libre)):

```basic
CONST MUSICCHANNEL = 15             ' la música tiene su propio canal; los efectos usan cualquiera libre

' un efecto en el primer canal libre, a su volumen; con todos los canales ocupados no se oye
SUB Effect (fx)
    SELECT CASE fx
    CASE FXSHOOT
        PLAYSOUND SNDSHOOT, , .35
    CASE FXBOOM
        PLAYSOUND SNDBOOM, , .6
    ...
    END SELECT
END SUB
```

La música empieza desde su primera nota al comienzo de cada nivel, en bucle:

```basic
    PLAYSOUND SNDTHEME, MUSICCHANNEL, MUSICVOLUME, 1, 1
```

### Pantallas y pausa

Tres pantallas, `STTITLE`, `STPLAY` y `STEND`, con un `ChangeState` como en los otros juegos. La pausa no es una pantalla propia, sino un indicador de la pantalla de juego: START congela el mundo y pausa la música, y otro START reanuda ambos:

```basic
SUB UpdatePlay
    IF PADPRESSED(BSTART) THEN
        paused = NOT paused
        IF paused THEN PAUSESOUND MUSICCHANNEL ELSE RESUMESOUND MUSICCHANNEL
    END IF
    IF paused THEN EXIT SUB

    WorldUpdate
    IF levelPhase = PHCLEARED AND endTimer <= 0 THEN
        IF level < LEVELCOUNT THEN
            LevelBegin level + 1, score, lives      ' el siguiente nivel, con la puntuación y las vidas que se llevan
        ELSE
            won = -1
            ChangeState STEND
        END IF
    ELSEIF levelPhase = PHLOST AND endTimer <= 0 THEN
        won = 0
        ChangeState STEND
    END IF
END SUB
```

Un fotograma en pausa dibuja el mundo exactamente igual que el último fotograma, así que nada se mueve: en la ejecución de [más abajo](#compararlo-con-la-compilación-en-c), los fotogramas del 702 al 759 son la misma imagen, píxel a píxel. `PAUSESOUND` conserva la posición de la música, mientras que `STOPSOUND` la perdería ([capítulo 9](09-sound.es.md#pausar-reanudar-detener)).

![El juego detenido en el fotograma 705 por la pausa: la nave con una fila de disparos delante, un disparo enemigo en el aire y un tanque en el suelo, todo quieto, la puntuación 000900 y tres vidas](images/ch12-paused.png)

### Dos niveles

El nivel 2 usa los mismos gráficos con otro mapa, un desplazamiento más rápido y oleadas más cargadas. `LevelBegin` carga un nivel y vacía todas las reservas, y recibe la puntuación y las vidas que el jugador trae del nivel anterior:

```basic
SUB LevelBegin (n, startScore, startLives)
    LoadLevel n
    level = n
    nextWave = 0
    camera = 0
    score = startScore
    lives = startLives
    levelPhase = PHPLAYING
    endTimer = 0
    FOR i = 0 TO MAXSHOTS - 1: shots(i).alive = 0: NEXT
    FOR i = 0 TO MAXDRONES - 1: drones(i).alive = 0: NEXT
    ...
    ShipSpawn
    PLAYSOUND SNDTHEME, MUSICCHANNEL, MUSICVOLUME, 1, 1
END SUB
```

![SECTOR 2: un suelo más bajo y accidentado de columnas cortas de hierba, tres disparos en el aire, la puntuación 002600 y una vida restante](images/ch12-sector2.png)

## Compararlo con la compilación en C

Starfall no tiene números aleatorios, así que dos compilaciones que reciben los mismos botones en los mismos fotogramas deben dibujar las mismas imágenes. El cartucho de V32BASIC y el de C de [la serie de C](../v32cc/12-tutorial-scroller.es.md) se ejecutaron en v32sim con la misma entrada programada: START en el título en el fotograma 100, A mantenido desde el fotograma 110 hasta el final, y una pausa del fotograma 700 al 760:

```sh
$ v32sim -r -q --fast --max-frames=6000 \
      --input='START@100-102,A@110-6000,START@700-701,START@760-761' \
      --screenshot-at=100-5900/50,705,740 --screenshot-file=bas-%d.png bin/scroller.v32
```

y lo mismo para el cartucho de C. Los 119 pares de capturas, desde el título pasando por el nivel 1, la pausa, el nivel 2 (al que se llega en el fotograma 2583 con 2600 puntos) y la pantalla de fin de partida (con 4300), son idénticos píxel a píxel. Eso comprueba todas las reglas: cada oleada en su fotograma, cada impacto, la altura de cada tanque, cada puntuación.

## Lo que cuesta

Según las estadísticas por fotograma de la misma ejecución de 6.000 fotogramas:

| | V32BASIC | V32BASIC, `--no-bounds-check` | C (v32cc) |
|---|---|---|---|
| CPU por fotograma durante el juego, media | 24,5% | 15,7% | 7,3% |
| el 95% de los fotogramas de juego por debajo de | 31,4% | 20,6% | 8,9% |
| el fotograma que carga el nivel 1 | 74% | 40% | menos del 11% |
| el fotograma que carga el nivel 2 | 81% | 44% | menos del 11% |

El juego nunca pierde un fotograma. Un fotograma de juego ocupa alrededor de una cuarta parte de la CPU, frente a algo más del 7% de la compilación en C del mismo juego, lo que deja un margen amplio en ambos casos. Los fotogramas pesados son los dos que cargan un nivel: 900 caracteres convertidos en tiles, y luego los 900 tiles recorridos en busca del suelo.

La diferencia con C está sobre todo en los arrays. V32BASIC comprueba cada subíndice, como hace QBasic, para que `a(i)` con un `i` incorrecto se detenga con `Subscript out of range` en lugar de sobrescribir otra cosa; en Starfall, casi todas las líneas leen un registro de una reserva. `--no-bounds-check` elimina las comprobaciones, y con ellas un tercio del coste de juego y la mitad del de carga. Desarrolla con las comprobaciones, y quítalas solo en un juego que ya se haya jugado de principio a fin, ya que entonces un subíndice incorrecto pasa desapercibido ([capítulo 6](06-game-loop-and-timing.es.md#abaratar-un-fotograma)).

## Compílalo y ejecútalo

```sh
$ cd examples/scroller
$ python3 make_assets.py                                     # assets/: ya están ahí
$ V32BASIC scroller.bas -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh
$ Vircon32 bin/scroller.v32
```

La cruceta pilota, A dispara, START pausa.

## Ideas para ampliarlo

- **Un tercer nivel.** Dibuja un mapa en `make_assets.py` (o escribe `terrain3.bi` a mano), añade una tabla `Level3:` y sube `LEVELCOUNT`. Solo los dos `IF` de `LoadLevel` necesitan un tercer caso.
- **Potenciadores.** Una nueva reserva de registros que se desplazan hacia la izquierda; tocar uno acorta `SHIPCOOLDOWN` durante un tiempo.
- **Un jefe final.** Un registro propio con muchos puntos de vida, lanzado por un nuevo tipo de oleada al final del nivel 2.
- **Puntuaciones máximas en la tarjeta,** como en el [capítulo 11](11-tutorial-snake.es.md#la-tarjeta-de-memoria).
- **Guarda los mapas como códigos de tile.** `make_assets.py` podría escribir los mapas como números en lugar de caracteres; `LoadLevel` haría entonces `READ` de cada código directamente en `tiles()`. Mide el fotograma de carga antes y después.

---

← [11. Tutorial: Snake](11-tutorial-snake.es.md) · [Índice](README.es.md) · [13. Datos, inclusiones y guardado](13-data-includes-and-saves.es.md) →
