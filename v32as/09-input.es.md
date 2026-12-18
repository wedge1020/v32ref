[English](09-input.md) | **Español** | [Français](09-input.fr.md)

# 9. Entrada

Una consola Vircon32 tiene cuatro puertos de mando y nada más que leer: ni teclado ni ratón. Cada mando
informa de sus once controles a través de puertos de E/S, y la información es más rica que "pulsado o
no": cada puerto contiene un **número de fotogramas con signo**, de modo que *pulsado en este
fotograma*, *mantenido durante n fotogramas* y *soltado en este fotograma* son todos una instrucción `in`
y una comparación, sin guardar ningún estado en tu programa. Este capítulo explica qué devuelven los
puertos, cómo seleccionar un mando, las técnicas construidas sobre ese contador (incluidas la
autorrepetición y la carga), y cómo probar la entrada sin tener un mando en la mano, usando `--input` y
`--input2` de v32sim.

La versión en Lua es el [capítulo 8 de v32lua](../v32lua/08-input.es.md); también cubre el teclado y el
ratón de ese entorno, que un cartucho de Vircon32 no tiene. Los puertos aparecen en la
[referencia del ensamblador](../asmref.es.md#input). Los programas están en
[`examples/ch09-input/`](examples/ch09-input/): `log.asm` (registra los valores en bruto de los puertos),
`monitor.asm` (un monitor en directo de cuatro mandos) y `patterns.asm` (las técnicas de este capítulo).

## Contenido

- [Qué devuelve una lectura](#qué-devuelve-una-lectura)
- [Seleccionar un mando](#seleccionar-un-mando)
- [Mantenido, pulsado y soltado](#mantenido-pulsado-y-soltado)
- [Autorrepetición y carga](#autorrepetición-y-carga)
- [Dos jugadores](#dos-jugadores)
- [Probar la entrada sin mando](#probar-la-entrada-sin-mando)
- [Juntándolo todo](#juntándolo-todo)

## Qué devuelve una lectura

Hay once puertos de control: `INP_GamepadLeft`, `Right`, `Up`, `Down` (la cruceta) e
`INP_GamepadButtonA`, `B`, `X`, `Y`, `L`, `R`, `Start`. Cada uno devuelve un **entero**, de la misma
forma:

| Valor | Significado |
|---|---|
| `n > 0` | mantenido, y este es el n-ésimo fotograma seguido (1 = el primer fotograma en que está pulsado) |
| `-n < 0` | no mantenido, y este es el n-ésimo fotograma seguido en que está suelto (-1 = el primer fotograma en que vuelve a estar suelto) |
| `3600` / `-3600` | los contadores se detienen en 3600 fotogramas, un minuto |
| `-3600` | también es lo que lee un botón que **nunca se ha tocado**, y lo que leen **todos los controles de un mando desconectado** |

El valor se **captura al inicio del fotograma**: leer un puerto dos veces en un fotograma da el mismo
número, y una pulsación que ocurre durante tu actualización se ve en el siguiente fotograma.

`log.asm` registra en RAM los puertos Right y Left del mando 1 y el puerto Right del mando 2 en cada uno
de sus primeros 24 fotogramas, y luego v32sim imprime la RAM (`--dump=100` imprime las primeras 100
palabras tras la ejecución). El guion mantiene Right en los fotogramas 3 a 7 y Left en los fotogramas 12
a 14 en el mando 1, y Right en los fotogramas 6 a 8 en el mando 2 (el fotograma 0 es el primero del
cartucho, no el de la BIOS):

```sh
$ v32as --build-scripts -o obj/log.vbin log.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=330 \
         --input='Right@3-7,Left@12-14' --input2='Right@6-8' --dump=100 bin/log.v32
```

Leídos como tres filas de 24 palabras (las primeras 24 líneas de salida son la primera fila, y así
sucesivamente), los valores son:

| Fotograma | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 | 16 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| mando 1 Right | -3600 | -3600 | -3600 | **1** | 2 | 3 | 4 | 5 | **-1** | -2 | -3 | -4 | -5 | -6 | -7 | -8 | -9 |
| mando 2 Right | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | **1** | 2 | 3 | **-1** | -2 | -3 | -4 | -5 | -6 | -7 | -8 |
| mando 1 Left | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | -3600 | **1** | 2 | 3 | **-1** | -2 |

Todo aquello sobre lo que se construye el capítulo está en esa tabla:

* Antes de tocarlo por primera vez, un control lee **-3600**, no -1 ni 0. "Soltado en este fotograma" es
  exactamente -1, así que un botón que nunca se ha pulsado *no* aparece como recién soltado.
* El fotograma en que baja es **1**; el fotograma en que sube es **-1**.
* El contador sigue avanzando en cualquiera de los dos sentidos mientras el estado no cambie.
* Cada mando es independiente: la columna del mando 2 sigue su propio guion.

La misma ejecución muestra `CONNECTED[0..3]`: `1 1 0 0`. `INP_GamepadConnected` lee 1 para un mando que
existe y 0 para uno que no (esta ejecución tenía un guion para el mando 2, así que v32sim lo conectó; la
misma ejecución sin `--input2` da `1 0 0 0`).

> [!NOTE]
> Las direcciones opuestas no son independientes. En una prueba en la que se mantuvo Left (fotogramas 8 a
> 10) mientras Right seguía mantenido (fotogramas 3 a 9), v32sim leyó Right como 1, 1, -1 y Left como -1,
> -1, 1 en los fotogramas 8, 9 y 10: el mando no puede informar de las dos a la vez. No pongas en un guion
> direcciones opuestas a la vez salvo que sea eso lo que quieres probar, y no dependas de lo que ve un juego
> en ese caso.

## Seleccionar un mando

Hay un solo juego de puertos de control y cuatro mandos: **`INP_SelectedGamepad`** (de 0 a 3) indica qué
mando describen los puertos de control. Escribe el número y luego lee. Un número fuera de rango se ignora
(se mantiene la selección anterior), y la selección persiste entre fotogramas y a lo largo de tu propio
código, así que la BIOS puede haber dejado seleccionado cualquier mando cuando arranca tu cartucho:
**selecciona el mando que quieres antes de leerlo**, y vuelve a seleccionarlo después de cualquier rutina
que seleccione otro.

```asm
    mov   R0, 0
    out   INP_SelectedGamepad, R0       ; el mando 1 es el número 0
    in    R1, INP_GamepadRight
```

`INP_GamepadConnected` también sigue la selección. Un bucle sobre los cuatro mandos ocupa, por tanto,
tres líneas (este es el principio de `log.asm`):

```asm
    mov   R1, 0                         ; R1 = número de mando
    mov   R2, CONNECTED                 ; dirección en RAM de los resultados
_conn:
    out   INP_SelectedGamepad, R1
    in    R0, INP_GamepadConnected
    mov   [R2], R0
    iadd  R2, 1
    iadd  R1, 1
    mov   R0, R1
    ilt   R0, 4
    jt    R0, _conn
```

Qué mandos existen depende de lo que esté conectado (en v32sim, el mando 1 está conectado y los demás
solo cuando un guion los maneja). Un juego que admite dos jugadores debe, por tanto, *comprobar*
`INP_GamepadConnected` antes de tratar el mando 2 como un jugador (consulta [Dos jugadores](#dos-jugadores)).

`monitor.asm` lo muestra todo en directo: una columna por mando, el indicador de conexión y el valor en
bruto de cada control (en verde mientras está mantenido, en gris cuando no):

```sh
$ v32as --build-scripts -o obj/monitor.vbin monitor.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=700 --screenshot-at=40 --screenshot-file=shot-%d.png \
         --input='A@5-60,Right@10-30,Start@20-22' --input2='B@15-45,Up@12-100' bin/monitor.v32
```

![el monitor de cuatro mandos: los mandos 1 y 2 conectados y con valores en directo, los mandos 3 y 4 no](images/ch09-monitor.png)

(Los mandos 3 y 4 muestran NOT CONNECTED y -3600 en todos los puertos; Right y Start del mando 1 muestran
-10 y -18, soltados desde hace ese número de fotogramas). El programa es una macro, `ROW "NAME", port`,
que imprime un nombre y el valor del puerto, llamada once veces por columna; úsala como herramienta de
diagnóstico en tu propio juego.

## Mantenido, pulsado y soltado

Los tres estados son tres comparaciones de un mismo `in`:

| Pregunta | Prueba | En `hw.inc` |
|---|---|---|
| mantenido (pulsado ahora) | puerto `> 0` | `HELD reg, port` |
| pulsado (ha bajado en este fotograma) | puerto `== 1` | `PRESSED reg, port` |
| soltado (ha subido en este fotograma) | puerto `== -1` | `in` e `ieq reg, -1` (sin macro) |
| mantenido durante al menos n fotogramas | puerto `>= n` | `in` e `ige` |

```asm
    PRESSED R0, INP_GamepadButtonA      ; R0 = 1 en el primer fotograma en que A está pulsado, si no 0
    jf      R0, _no_a
    ...                                 ; disparar, saltar, alternar: una vez por pulsación
_no_a:
```

`jf` y `jt` comprueban un registro, así que estas macros dejan un 0/1 sobre el que puedes saltar. Usa
**mantenido** para las cosas que continúan (caminar, un botón de disparo mantenido), **pulsado** para las
que ocurren una vez por pulsación (saltar, abrir un menú, cambiar una opción, disparar un tiro) y
**soltado** para las que ocurren al soltar (un disparo cargado, un botón que también hay que "soltar"
para que cuente). Como el puerto cuenta, rara vez necesitas una variable de "estaba pulsado en el
fotograma anterior": `patterns.asm` no tiene ninguna para A ni para X.

Algunos detalles que muerden:

* **Comprueba "pulsado" con `== 1`, no con `> 0`**: `> 0` es "mantenido" y se dispara en cada fotograma.
* **Una pulsación que empieza durante un fotograma de pausa o de carga se pierde para "pulsado"** si tu
  código no leyó el puerto en ese fotograma: el valor pasa a 2. Lee en cada fotograma, incluso en un estado
  que ignora el botón, si necesitas captar cada pulsación (o comprueba 1 o 2, en estados en los que se puede
  entrar con el botón pulsado).
* **Diagonales:** la cruceta son cuatro puertos independientes, así que una diagonal son dos "mantenidos",
  no un ángulo. Normaliza si importa la velocidad en diagonal.

## Autorrepetición y carga

Como el puerto cuenta fotogramas, **es su propio temporizador**. Dos patrones de `patterns.asm`:

**Autorrepetición**: actuar en el primer fotograma y, tras un retardo, actuar cada pocos fotogramas, como
la tecla del cursor de un editor de texto. El contador menos el retardo, módulo la frecuencia:

```asm
%define REPEAT_DELAY  20                ; fotogramas mantenido antes de que empiece la repetición
%define REPEAT_RATE   6                 ; después, una repetición cada tantos fotogramas

; REPEAT reg, tmp, port    reg = 1 en el fotograma en que baja el botón, y otra vez cada
;   REPEAT_RATE fotogramas una vez mantenido durante REPEAT_DELAY; si no, 0.
%macro REPEAT 3
    in    %1, %3
    mov   %2, %1
    ieq   %2, 1
    jt    %2, %%yes                     ; el primer fotograma
    mov   %2, %1
    igt   %2, REPEAT_DELAY
    jf    %2, %%no                      ; no se ha mantenido lo suficiente
    isub  %1, REPEAT_DELAY
    imod  %1, REPEAT_RATE
    ieq   %1, 0                         ; en cada REPEAT_RATE-ésimo fotograma tras el retardo
    jmp   %%done
%%yes:
    mov   %1, 1
    jmp   %%done
%%no:
    mov   %1, 0
%%done:
%endmacro
```

(Las etiquetas `%%` pertenecen a cada expansión, así que la macro se puede usar dos veces, para Up y para
Down; consulta el [capítulo 6](06-preprocessor-and-macros.es.md#etiquetas-locales)). Usa
`REPEAT R0, R1, INP_GamepadDown` y comprueba `R0`: el menú de cinco opciones avanza un paso con la
pulsación, espera 20 fotogramas y luego avanza cada 6. `imod` es el resto con signo, y aquí el contador es
positivo.

**Carga**: el puerto *es* la carga mientras el botón está mantenido, así que no se guarda ningún
contador. Limítalo, muéstralo y dispara al soltar con el valor del fotograma anterior:

```asm
    in    R0, INP_GamepadButtonB
    ieq   R0, -1                        ; ¿soltado en este fotograma?
    jf    R0, _no_fire
    mov   R0, [LAST_CHARGE]             ; la carga del último fotograma en que se mantuvo
    mov   [LAST_SHOT], R0
_no_fire:
    in    R0, INP_GamepadButtonB
    CLAMP R0, 0, MAX_CHARGE             ; <= 0 significa no mantenido: la carga es 0
    mov   [LAST_CHARGE], R0
```

Un segundo patrón del mismo programa es una **velocidad** controlada por la cruceta: las direcciones
mantenidas suman `ACCEL` en cada fotograma, el rozamiento resta `FRICTION` hacia 0 cuando no se mantiene
ninguna, la velocidad se limita y la posición (en 1/16 de píxel) la integra. Esa es la macro
`ACCELERATE vel, minus_port, plus_port`, una vez por eje; es el principio de cualquier juego con inercia.
Ejecútalo:

```sh
$ v32as --build-scripts -o obj/patterns.vbin patterns.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=700 --screenshot-at=100 --screenshot-file=shot-%d.png \
         --input='Down@5-30,A@40-42,X@45-47,B@50-110,Right@60-90,Down@70-85' bin/patterns.v32
```

![el menú con su cursor, los contadores, la barra de carga y la pelota en la arena](images/ch09-patterns.png)

## Dos jugadores

Dos jugadores son el mismo código con otro mando seleccionado. Escribe la actualización como una
**rutina que recibe el número de mando** (o recorre una lista de jugadores) y guarda el estado de cada
jugador en un array indexado por ese número, en lugar de copiar el código:

```asm
; _update_player: R0 = número de jugador (0..3); la x del jugador es PLAYER_X[R0]
_update_player:
    out   INP_SelectedGamepad, R0       ; cada `in` de abajo lee este mando
    in    R1, INP_GamepadLeft
    ...
    ret

    mov   R0, 0
    call  _update_player
    mov   R0, 1
    call  _update_player
```

(`patterns.asm` es de un solo jugador; `monitor.asm` muestra el bucle sobre los cuatro mandos con una
dirección base por columna). Lo que es específico de dos jugadores:

* **Comprueba `INP_GamepadConnected`** para el segundo mando una vez al arrancar (o en cada fotograma, si
  el jugador puede conectarlo más tarde: un juego puede dejar que el jugador 2 se *una* cuando el mando 2
  informe de Start por primera vez). Un mando desconectado lee -3600 en todos los puertos, que es "no
  mantenido" y nunca "pulsado", así que un juego al que no le importe simplemente trata al jugador ausente
  como inactivo.
* **Un mando seleccionado cada vez**: el bucle debe seleccionar antes de leer. Una rutina que deja
  seleccionado el otro mando es el fallo típico de dos jugadores: el jugador 1 se mueve con los botones
  del jugador 2.
* **Estado por jugador en memoria**: con 4 mandos y registros de tamaño fijo, `[PLAYER_X + R0]` no está
  permitido (una dirección es `[register + integer]`), así que calcula la dirección en un registro:
  `mov R2, R0` / `iadd R2, PLAYER_X` / `mov R3, [R2]`.
* En v32sim, `--input` maneja el mando 1 y `--input2` el mando 2 (`--input-port=N` mueve el primer guion a
  otro mando), que es lo que usó el registro de arriba.

## Probar la entrada sin mando

Todos los programas de aquí se ejecutaron en v32sim con entrada guionizada: sin teclado y sin mando. La
sintaxis es `BUTTON[+BUTTON]@FIRST-LAST,...`, donde los fotogramas cuentan desde el primero del cartucho
(el logotipo de la BIOS no cuenta) y los nombres son `Left`, `Right`, `Up`, `Down`, `A`, `B`, `X`, `Y`,
`L`, `R`, `Start`. Con `--screenshot-at=FRAMES` obtienes una imagen en cualquier fotograma, y con `--dump`
la RAM al final: estas dos cubren casi cualquier prueba de entrada. Para un guion más largo,
`--input=@FILE` lo lee de un archivo. La técnica para una prueba de regresión es la que muestra
`log.asm`: **registra en RAM lo que devuelven los puertos, ejecuta con un guion y compara el volcado con lo
que la tabla de arriba dice que debe ser**.

## Juntándolo todo

Compila los tres programas desde `examples/ch09-input` como se muestra arriba. Cosas que probar:

* En `patterns.asm`, haz que el menú dé la vuelta **solo con una pulsación**, nunca con una repetición, de
  modo que mantener Down se detenga en la última opción.
* Añade un **doble toque**: recuerda el fotograma de la última pulsación (usa `TIM_FrameCounter`) y
  compara.
* Haz que `log.asm` registre el puerto **Start** del mando 1 a lo largo de una pausa y mira qué lee un
  botón mantenido durante un cambio de estado.
* Escribe `_update_player` para dos naves que se manejan con la cruceta y disparan con A, y pruébalo con
  `--input` y `--input2`.

---

← [8. Gráficos](08-graphics.es.md) · [Índice](README.es.md) · [10. Sonido](10-sound.es.md) →
