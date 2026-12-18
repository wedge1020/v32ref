[English](07-game-loop-and-timing.md) | **Español** | [Français](07-game-loop-and-timing.fr.md)

# 7. Bucle de juego y temporización

Un juego de Vircon32 es un bucle que hace una cantidad limitada de trabajo y luego dice
"he terminado con este fotograma" con una sola instrucción, `wait`. Todo lo relativo a la
temporización se deriva de eso: la consola tiene un reloj fijo, presupuestos fijos y no
hay delta time. Este capítulo explica el modelo de fotograma, el esqueleto de un bucle
principal en ensamblador, cómo dividir un fotograma en actualización y dibujo, cómo
construir **máquinas de estados** con una tabla de saltos, cómo medir lo que cuesta un
fotograma con el propio contador de ciclos de la consola, cómo contar el tiempo en
fotogramas, y cómo se comporta el generador de números aleatorios y cómo hay que
sembrarlo.

Necesitas el [capítulo 4](04-assembly-essentials.es.md) (registros, `call`/`ret`, la pila) y
el [capítulo 6](06-preprocessor-and-macros.es.md) (macros y la biblioteca de ejemplo). La
versión en Lua de este capítulo es el [capítulo 6 de v32lua](../v32lua/06-game-loop-and-timing.es.md);
la comparación es interesante, porque allí el compilador escribe el bucle de `wait` por
ti y aquí lo escribes tú. Los programas están en [`examples/ch07-loop/`](examples/ch07-loop/):
`dodge.asm` (un juego completo), `measure.asm` (un medidor de ciclos), `rng.asm` y
`overrun.asm`.

## Contenido

- [El modelo de fotograma](#el-modelo-de-fotograma)
- [El bucle principal](#el-bucle-principal)
- [Máquinas de estados](#máquinas-de-estados)
- [Temporizadores y el contador de fotogramas](#temporizadores-y-el-contador-de-fotogramas)
- [El presupuesto de ciclos](#el-presupuesto-de-ciclos)
- [Números aleatorios](#números-aleatorios)
- [Juntándolo todo](#juntándolo-todo)

## El modelo de fotograma

La consola ejecuta un **fotograma** cada vez, 60 por segundo. Un fotograma tiene tres
fases (las reglas exactas están en [Cómo se ejecuta un fotograma](../asmref.es.md#cómo-se-ejecuta-un-fotograma)):

1. **Inicio del fotograma.** El contador de fotogramas avanza, el contador de ciclos se
   pone a 0, se rellena el presupuesto de píxeles de la GPU, la SPU produce el audio de
   este fotograma a partir de las órdenes que diste en el anterior, y se capturan los
   mandos (lo que lees no cambia durante el fotograma).
2. **Se ejecuta tu código**, una instrucción por ciclo, hasta que ejecuta `wait` (o `hlt`)
   o ha gastado los 250.000 ciclos del fotograma.
3. **Fin del fotograma.** Empieza el siguiente fotograma.

```mermaid
sequenceDiagram
    participant H as Consola (inicio del fotograma)
    participant C as Tu código (CPU)
    participant G as GPU
    participant S as SPU
    H->>H: TIM_FrameCounter + 1, TIM_CycleCounter = 0
    H->>G: rellena el presupuesto de píxeles (2.073.600)
    H->>S: mezcla el audio de este fotograma
    H->>C: mandos capturados, ejecuta
    C->>C: in INP_..., actualiza el estado del juego
    C->>G: out GPU_..., borra, dibuja (cada dibujo gasta píxeles)
    C->>S: out SPU_... (se oye desde el SIGUIENTE fotograma)
    C->>H: wait (se salta el resto del fotograma)
    Note over H,C: empieza el siguiente fotograma
```

Los presupuestos ([Referencia rápida del sistema](../asmref.es.md#referencia-rápida-del-sistema)):

| Presupuesto | Por fotograma | Por segundo |
|---|---|---|
| Ciclos de CPU | 250.000 | 15.000.000 |
| Píxeles de GPU | 9 x 640 x 360 = 2.073.600 | unos 124 millones |
| Muestras de audio por canal | 735 | 44.100 |

Dos consecuencias dan forma a todos los juegos:

* **Un fotograma que termina antes espera.** `wait` devuelve el resto del fotograma; el
  siguiente fotograma no empieza antes ni dura más. Eso es lo que fija el juego a 60 fps.
  Un programa que necesita una décima parte del presupuesto sigue funcionando a 60 fps
  exactos, con el 90% de la CPU dormida.
* **Un fotograma que se pasa del presupuesto se ralentiza.** Más de 250.000 ciclos entre
  dos `wait` y la CPU se corta en el límite del fotograma; su trabajo **continúa en el
  siguiente fotograma**. No hay salto de fotogramas ni recuperación: el juego simplemente
  va a la mitad de velocidad (o a un tercio...). La siguiente sección lo mide.

Cada instrucción cuesta un ciclo (y cada palabra que copian `movs` o `sets` es un ciclo),
así que los ciclos son simplemente *instrucciones ejecutadas*. El presupuesto es generoso:
unos cuantos miles de sentencias sencillas por fotograma, frente a un juego en Lua que
gasta de 10 a 20 instrucciones por sentencia.

> [!NOTE]
> La entrada se **captura** una vez por fotograma, así que leer un botón dos veces en un
> fotograma da el mismo valor; las órdenes de sonido y de dibujo se ven como un solo lote.
> Nunca necesitas sincronizarte con nada: haz tu trabajo y luego `wait`.

## El bucle principal

La CPU empieza en la primera palabra del cartucho ([capítulo 6](06-preprocessor-and-macros.es.md#incluir-al-principio-incluir-al-final)),
así que el programa es: preparar una vez y luego repetir. El esqueleto, de `dodge.asm`:

```asm
_main:
    ...                                 ; preparación única: variables, reservas, el primer estado
_frame:
    ; ----- actualizar: leer la entrada, mover cosas, decidir qué pasa -------------
    ...
    ; ----- dibujar: todo lo que ve el jugador ----------------------------------------
    CLEAR COLOR_DARKBLUE
    ...
    wait                                ; se devuelve el resto del fotograma
    jmp   _frame
```

Cuatro reglas, cada una impuesta por el hardware:

1. **Exactamente un `wait` por pasada del bucle, y todos los caminos llegan a él.** Si lo
   olvidas, el programa recorre el bucle a toda velocidad y se corta a los 250.000 ciclos;
   el juego va entonces a un ritmo impredecible y, como el corte puede caer en mitad del
   dibujo, puede mostrar una imagen a medio dibujar. No hay ningún aviso: la CPU no sabe
   que es un juego.
2. **Primero actualiza, luego dibuja.** Ambos leen las mismas variables de estado;
   mantenerlos separados te permite saltarte el dibujo (una pausa, una transición) sin
   alterar la lógica, y el código de dibujo nunca cambia el juego.
3. **Borra y luego dibuja, en cada fotograma** (o no lo hagas a propósito: estelas, o un
   borrado translúcido para un desenfoque de movimiento). La pantalla no se borra sola.
   Un borrado cuesta media pantalla del presupuesto de píxeles, consulta el
   [capítulo 8](08-graphics.es.md#el-presupuesto-de-píxeles).
4. **Haz todo tu trabajo entre dos `wait`.** Lo que dejes sin hacer se hace en el siguiente
   fotograma, tarde: sonido y dibujo incluidos.

Dos formas habituales de hacer pausas: `WAIT_FRAMES n` de `v32as.inc` (n `wait` seguidos,
para una espera bloqueante como una pantalla de título) y un contador en RAM que se
decrementa una vez por fotograma (un temporizador durante el cual el bucle sigue
dibujando).

> [!WARNING]
> Un `wait` dentro de una rutina termina el fotograma *entero*, se llame desde donde se
> llame. Eso es útil (una rutina bloqueante `_wait_seconds` que repite `wait`), pero recuerda
> que no se dibuja ni se actualiza nada mientras estás dentro, a menos que la rutina lo haga.

## Máquinas de estados

Un juego tiene pantallas: título, juego, pausa, fin de partida. La estructura estándar es
una **máquina de estados**: una variable en RAM dice en qué pantalla estás, y cada estado
tiene una rutina de actualización y una de dibujo. El ensamblador no tiene `switch`, pero
tiene algo mejor para esto: una **tabla de saltos**. `dodge.asm` tiene cuatro estados:

```asm
; los estados: el número es la posición en las tablas de saltos
%define STATE_TITLE   0
%define STATE_PLAY    1
%define STATE_OVER    2
%define STATE_PAUSE   3
...
_update_table:
    pointer _update_title, _update_play, _update_over, _update_pause
_draw_table:
    pointer _draw_title, _draw_play, _draw_over, _draw_pause
```

`pointer` es una directiva de datos: una palabra por etiqueta, que contiene la
**dirección** de la etiqueta. La tabla son datos de solo lectura en ROM, y `[table + state]`
es la dirección de la rutina de ese estado. El despacho en el bucle de fotogramas:

```asm
_frame:
    mov   R0, [STATE]
    mov   R1, _update_table
    iadd  R0, R1                        ; R0 = dirección de la entrada de la tabla
    mov   R0, [R0]                      ; R0 = la dirección de la rutina
    call  R0                            ; una llamada indirecta a través de un registro
    ...
```

¿Por qué tres instrucciones de aritmética de direcciones y no un solo `mov`? Un operando
de memoria es `[register]`, `[register + integer]` o `[label]`: no puede sumar una etiqueta
y un registro (consulta las [formas de operando](../asmref.es.md#tamaño-de-las-instrucciones-y-formas-de-los-operandos)).
Así que la dirección de la tabla va a un registro y se le suma el número de estado. Por el
mismo motivo se rechaza `iadd R0, _update_table` (el inmediato de `iadd` debe ser un entero,
no una etiqueta): carga antes la etiqueta con `mov`.

> [!NOTE]
> Tanto `call R0` como `jmp R0` se ensamblan: el operando de `call` y `jmp` es "un registro o
> una dirección" (comprobado con v32as). `call` a través de un registro vuelve a la siguiente
> instrucción como siempre; `jmp R0` es la forma que hay que usar para una transferencia sin
> vuelta, una "llamada de cola" al siguiente estado. No existe la forma `call [R0]`.

Una transición es una asignación, `mov [STATE], R0` con el número del nuevo estado. Las
reglas que mantienen una máquina de estados lejos de los problemas:

* **Reinicia el mundo al entrar en un estado, no al salir de él.** El `_start_game` de
  `dodge.asm` vacía la reserva, reinicia la puntuación y los temporizadores, y siembra el
  RNG, y luego establece `STATE_PLAY`. Todos los caminos hacia el juego (desde el título,
  tras un fin de partida) pasan por ahí, así que todos empiezan igual.
* **Mantén la rutina de dibujo libre de efectos secundarios**, para que `_draw_over` pueda
  llamar a `_draw_play` y pintar el campo de juego congelado detrás de su mensaje.
  `_draw_pause` hace lo mismo.
* **Un número de estado fuera de rango salta a través de lo que haya después de la
  tabla.** Un número erróneo es un cuelgue. Mantén los `%define` junto a la tabla, en el
  mismo orden (un comentario en la tabla que lo diga no cuesta nada), o haz que una macro
  construya ambos a partir de una sola lista.
* **Para dos o tres estados, una cadena de comparaciones sirve igual** (`ieq R0, 1` / `jt`
  ...). La tabla gana a partir de unos cuatro estados, y cuando se pueden añadir estados sin
  editar el código del despacho.

## Temporizadores y el contador de fotogramas

El tiempo son **fotogramas**. Expresa las velocidades en unidades por fotograma
(`PLAYER_SPEED` son 5 píxeles por fotograma, es decir, 300 píxeles por segundo) y las
duraciones como número de fotogramas (3 segundos son 180). No hay delta time, ni hace
falta: cada fotograma dura 1/60 s.

Dos formas de contar:

* **Tu propio contador**, una variable en RAM que incrementas mientras dura el estado.
  `FRAME` en `dodge.asm` cuenta los fotogramas pasados *jugando*; se detiene cuando el
  juego está en pausa, y `FRAME / 60` son los segundos sobrevividos (`idiv R2, 60`).
  También es el diseño adecuado para un tiempo de recarga: pon `COOLDOWN` a 15 cuando el
  arma dispara, decreméntalo en cada fotograma y vuelve a disparar cuando llegue a 0.
* **El contador del hardware**, `in R0, TIM_FrameCounter`: fotogramas desde el encendido,
  siempre en marcha (**no** se pausa con tu juego y no empieza en 0 cuando empieza tu
  código: primero se ejecuta la BIOS, y un cartucho en v32sim empieza hacia el fotograma
  250). Úsalo para relojes de animación (`TIM_FrameCounter / 8 mod 4` es una animación de
  cuatro fotogramas a 7,5 pasos por segundo) y para *diferencias* ("cuántos fotogramas han
  pasado desde que lo anoté"). El primer fotograma de ejecución lee 1.

"Cada N fotogramas" es un módulo: `imod R0, R1` deja 0 en cada N-ésimo fotograma. En
`_update_play`:

```asm
    mov   R0, [FRAME]
    INC   R0
    mov   [FRAME], R0
    ; un temporizador por módulo: genera un bloque cada SPAWN_EVERY fotogramas
    mov   R1, [SPAWN_EVERY]
    imod  R0, R1
    jt    R0, _up_no_spawn              ; el resto no es 0: no toca en este fotograma
    call  _spawn_block
    ; aumentar la dificultad: cada 300 fotogramas (5 s) acorta el intervalo, hasta 12
    mov   R0, [FRAME]
    imod  R0, 300
    jt    R0, _up_no_spawn
    mov   R0, [SPAWN_EVERY]
    isub  R0, 4
    imax  R0, 12
    mov   [SPAWN_EVERY], R0
_up_no_spawn:
```

`imod` e `idiv` son las instrucciones más caras que usarás a menudo (aun así cuestan un
ciclo en esta CPU; el coste está en el tamaño del código y en tener que pensar). Los
puertos de fecha y hora (`TIM_CurrentDate`, `TIM_CurrentTime`, consulta
[asmref](../asmref.es.md#time)) son el reloj de pared, solo para cosas como una función diaria
o una semilla; el tiempo del juego son fotogramas.

## El presupuesto de ciclos

Vircon32 te da dos medidores exactos. El de la CPU es `TIM_CycleCounter`: los ciclos
transcurridos **en el fotograma actual**. Leerlo es un `in`, y la primera instrucción de
un fotograma lee 1.

```asm
    in    R10, TIM_CycleCounter
    ...                                 ; el código a medir
    in    R9, TIM_CycleCounter
    isub  R9, R10                       ; = el coste + 1: el segundo `in` es en sí un ciclo
```

`examples/ch07-loop/measure.asm` envuelve eso en dos macros, `TIME_BEGIN` y `TIME_END slot`,
ejecuta unas cuantas operaciones, guarda los resultados en RAM y los imprime (R10 y R9 son
los registros auxiliares de las macros; el `slot` es el índice en RAM, construido con
`%eval` porque un operando de memoria no puede hacer aritmética). Los resultados, en
ciclos:

![el medidor de ciclos](images/ch07-cycles.png)

| Prueba | Ciclos | Por qué |
|---|---|---|
| nada entre las dos lecturas | 0 | el coste propio del medidor se anula |
| `CLEAR COLOR_BLACK` (macro) | 3 | `mov` + 2 x `out` |
| `DEFINE_REGION` con 7 valores (macro) | 14 | 7 x (`mov` + `out`) |
| `_fill_rect` con su preparación de 5 registros | 28 | 5 `mov`, el `call`, la rutina |
| `_print_string` de 5 caracteres | 54 | unos 10 por carácter |
| `_print_int` de 5 dígitos | 90 | separar, apilar, desapilar, dibujar |
| poner a cero 100 palabras con un bucle de 4 instrucciones | 403 | 3 + 100 x 4 |
| lo mismo con `sets` | 103 | 3 de preparación + **un ciclo por palabra** |

(Las dos últimas líneas son la razón para conocer `movs` y `sets`: las copias y los
rellenos de bloques cuestan un ciclo por palabra en lugar de las cuatro de un bucle. El
[capítulo 16](16-advanced-features.es.md#rendimiento) vuelve sobre esto). Puedes leer los
mismos números de la RAM: `v32sim ... --dump=8@0x20 bin/measure.v32` imprime
`0 3 14 28 54 90 403 103`, uno por línea.

La misma idea se aplica a un juego entero. `dodge.asm` guarda el contador justo antes de su
`wait` y muestra en pantalla el valor del último fotograma cuando pulsas **Y**; v32sim mide
lo mismo desde fuera:

```sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=1500 --seed=1 \
         --frame-stats=stats.csv --frame-stats-skip=250 \
         --input='Start@10-12,Left@400-440' bin/dodge.v32
[frame-stats] 1250 frames (first 250 skipped), csv stats.csv
[frame-stats] cpu: mean 0.22%  p95 0.23%  max 0.34%  frames at 100%: 0
[frame-stats] gpu: mean 5.89%  p95 5.91%  max 6.02%  frames at 100%: 0
```

(`--frame-stats-skip=250` deja fuera el logotipo de la BIOS, que también ejecuta
fotogramas). El juego gasta alrededor del 0,22% del presupuesto de CPU: unos 550 de 250.000
ciclos. El medidor del juego dice lo mismo (entre unos 500 y 700 ciclos en un fotograma
cargado). Tienes sitio para **cientos de veces** más lógica de juego; el presupuesto de
píxeles (6%) es el mayor consumidor, y la mayor parte se la llevan el texto y las llamadas a
`_fill_rect`. No optimices antes de medir.

> [!TIP]
> No uses `v32sim --fixed-cycles` mientras mides: hace que `TIM_CycleCounter` lea siempre 0
> para que los programas que se siembran con él se repitan. Usa `--seed=N` para la
> repetibilidad.

### Qué hace un exceso de ciclos

`overrun.asm` repite 150.000 veces un cuerpo de 2 instrucciones, así que una pasada son
300.000 ciclos, y luego hace `wait`. El CSV por fotograma, en las columnas
`frame,cycles,cpu_pct,end`:

```text
251,250000,100.00,b
252,50067,20.03,w
253,250000,100.00,b
254,50003,20.00,w
255,250000,100.00,b
256,50003,20.00,w
```

`b` es un fotograma terminado porque se agotó el presupuesto, `w` uno terminado por `wait`.
La pasada empieza en un fotograma, **se corta a los 250.000 ciclos** y se reanuda en el
siguiente fotograma donde lo dejó, termina los 50.000 ciclos que le quedan y llega al
`wait`. Así que cada pasada ocupa dos fotogramas: el juego va a 30 fps, exactamente como se
describió arriba, y el resumen informa de `frames at 100%: 75` de 150. Un juego cuya
actualización a veces se pasa del presupuesto muestra lo mismo como un breve tirón.

## Números aleatorios

El generador es congruencial lineal; `in R0, RNG_CurrentValue` lee el valor **actual** y lo
hace avanzar, y `out RNG_CurrentValue, R0` lo siembra
([RNG en la referencia](../asmref.es.md#rng)). Ejecuta `examples/ch07-loop/rng.asm` e imprime
lo que dice la referencia:

![los primeros valores tras el reinicio y tras sembrar](images/ch07-rng.png)

* **Es determinista desde el reinicio.** Los primeros valores son 1, 48271, 182605794,
  1291394886...; un juego que nunca siembra se juega igual en cada arranque. Es perfecto para
  una repetición o una prueba, y un error para un juego.
* **Siémbralo con algo que varíe**: en un juego, `TIM_FrameCounter` en el momento en que el
  jugador pulsa Start (depende de cuánto tiempo haya mirado la pantalla de título; el
  `_start_game` de `dodge.asm` hace `in R0, TIM_FrameCounter` / `out RNG_CurrentValue, R0`),
  o el reloj `TIM_CurrentTime`.
* **Una semilla de 0 se ignora** (bloquearía el generador): la línea "after seed 0" de
  `rng.asm` muestra cómo la secuencia simplemente sigue. Sembrar con 12345 hace que las
  siguientes lecturas sean 12345, 595905495, 1558181227.
* **Los valores son siempre positivos** (de 1 a 2.147.483.646), así que `imod` da un resto
  limpio no negativo.
* **Reduce con `imod`, nunca con `and`.** Los bits bajos de este tipo de generador son
  débiles. Un dado: `in R2, RNG_CurrentValue` / `imod R2, 6` / `iadd R2, 1`. Un rango
  `lo..hi` es `imod` por `hi - lo + 1` y luego `iadd lo`; `_spawn_block` usa
  `imod R0, 32` / `iadd R0, 16` para un ancho de 16 a 47.
* **Una semilla fija da un nivel reproducible**, si consumes los valores en el mismo orden.
  Mantén las llamadas aleatorias fuera del código que se ejecuta un número variable de veces
  (como el dibujo).
* **Cada `in` consume un valor.** Leerlo dos veces da dos números distintos. No lo leas
  "para echarle un vistazo".

Para una ejecución de v32sim que siempre empiece igual, `--seed=N` siembra el generador al
arrancar.

## Juntándolo todo

[`examples/ch07-loop/dodge.asm`](examples/ch07-loop/dodge.asm) es un juego completo sin recursos (usa
la fuente de la BIOS y `_fill_rect`): esquiva los bloques que caen con **Left** y **Right**; **Start**
empieza, pausa y vuelve al título; **Y** muestra el medidor de ciclos. Es la versión en ensamblador de
[`dodge.lua` en Lua](../v32lua/06-game-loop-and-timing.es.md#juntándolo-todo).

```sh
$ cd examples/ch07-loop
$ v32as --build-scripts -o obj/dodge.vbin dodge.asm && ./Make.sh
$ v32sim -B StandardBios.v32 --fast -q -r -x --max-frames=1500 --seed=1 \
         --screenshot-at=500 --screenshot-file=shot-%d.png \
         --input='Start@10-12,Left@400-440,Y@450-452' bin/dodge.v32
```

![fin de partida después de que un bloque golpee al jugador, con el medidor de ciclos](images/ch07-dodge.png)

Lo que demuestra:

* Un **bucle de fotogramas** con actualización, dibujo y un solo `wait`; la actualización y el dibujo se
  llaman a través de dos tablas de saltos indexadas por el número de estado.
* Una máquina **TITLE / PLAY / OVER / PAUSE** en la que `_start_game` lo reinicia todo al entrar y siembra
  el RNG con `TIM_FrameCounter`.
* **Una reserva** (pool): doce registros de bloque en RAM (`BLOCKS`, `NBLOCKS`, `BLOCK_SIZE` y los
  desplazamientos `B_X`, `B_Y` ...), así que no se crea ni se destruye nada mientras se juega. A un
  registro se accede a través de un registro puntero, `[R1 + B_Y]`, y el bucle avanza el puntero en
  `BLOCK_SIZE`: la forma de expresar en ensamblador "un array de estructuras".
* Movimiento de **paso fijo** en píxeles por fotograma y **temporizadores por módulo**: el intervalo de
  aparición y la velocidad crecen con `FRAME`.
* **Colisión AABB**: cuatro comparaciones, cada una con un `jt` de salida cuando las cajas no pueden
  solaparse.
* El medidor de ciclos y el coste en píxeles, ambos medidos más arriba.

Ejecútalo con la entrada de arriba: Start en el fotograma 10 empieza una partida, los primeros bloques
aparecen a los 40 fotogramas y caen a entre 2 y 4 píxeles por fotograma, un bloque golpea al jugador a los
dos segundos aproximadamente ("SURVIVED 2"), y el medidor muestra 671 ciclos en ese fotograma. La
compilación optimizada (`bin/dodgeOpt.v32`, generada por `Make.sh`) juega igual.

Algunas cosas que probar:

* Sube `NBLOCKS` a 100 y la frecuencia de aparición, y observa el medidor y `--frame-stats`. ¿En qué punto
  pasa a ser el límite el presupuesto de píxeles y no la CPU?
* Añade un quinto estado `STATE_LEVELUP` con un rótulo de un segundo (un contador en RAM); solo cambian las
  dos tablas y un `%define`.
* Sustituye las cadenas de comparaciones de la prueba de colisión por una macro `AABB` que reciba los cuatro
  bordes de la caja.

---

← [6. El preprocesador y las macros](06-preprocessor-and-macros.es.md) · [Índice](README.es.md) · [8. Gráficos](08-graphics.es.md) →
