[English](14-speed.md) | **Español** | [Français](14-speed.fr.md)

# 14. Velocidad

El capítulo 13 midió el *juego*: cuánto usa del fotograma de la consola. Este capítulo mide *v32sim*: cuánto tarda, en tu propio tiempo, en ejecutar ese fotograma. Las dos cosas no tienen relación. Un juego que usa el 3 % de la CPU de la consola puede costarle a v32sim varios segundos por minuto de juego, y cuántos segundos depende de opciones que no cambian nada que el juego pueda ver.

Eso importa en cuanto las ejecuciones son largas o numerosas: una batería de cien scripts (capítulo 12), un perfil de diez minutos de juego, una prueba de humo de todos los cartuchos. El programa vuelve a ser Starfall, desde `v32as/examples/scroller`, con START en el fotograma 30 y el cañón mantenido desde el fotograma 60 hasta el 2990. Todos los tiempos son de una máquina Linux corriente; los tuyos serán distintos, pero las proporciones no cambiarán mucho.

## Contenido

- [Tiempo real, el valor por defecto](#tiempo-real-el-valor-por-defecto)
- [Otra velocidad: --frame-us](#otra-velocidad---frame-us)
- [Lo más rápido posible: --fast](#lo-más-rápido-posible---fast)
- [En qué gasta v32sim su tiempo: --time-breakdown](#en-qué-gasta-v32sim-su-tiempo---time-breakdown)
- [Pintado diferido](#pintado-diferido)
- [Turbo](#turbo)
- [Los mismos resultados en todos los modos](#los-mismos-resultados-en-todos-los-modos)
- [Elegir un modo](#elegir-un-modo)
- [Resumen](#resumen)

## Tiempo real, el valor por defecto

Salvo que se le diga otra cosa, v32sim se ejecuta a la velocidad de la consola, 60 fotogramas por segundo, como el emulador. Ejecuta cada fotograma tan deprisa como puede y luego duerme hasta que se cumplen los 16.666 microsegundos del fotograma:

```sh
$ time v32sim -r -q --max-frames=300 --input='START@30,A@60-2990' bin/scroller.v32 </dev/null
real    0m5.61s
```

300 fotogramas, cinco segundos, como en la consola. Lo mismo ocurre en una sesión: `run 120` en un archivo de órdenes tarda dos segundos salvo que `--fast` esté en la línea de órdenes, y por eso el capítulo 9 te decía que añadieras `--fast` a todos los scripts.

El tiempo real es lo adecuado cuando algo *fuera* del simulador vive al ritmo del reloj: tú, escribiendo en un teclado v32io con `--tty` (capítulo 10, donde Ctrl-\ quita y repone el límite con el programa en marcha); un host v32dev en otro proceso, o un programa al otro extremo de una conexión `serial:tcp` (capítulo 15). Para todo lo demás, es esperar a nada.

## Otra velocidad: --frame-us

`--frame-us=N` fija la duración de un fotograma en microsegundos. El doble del valor por defecto juega a media velocidad, lo que es más fácil de seguir cuando miras la consola o un terminal serie:

```sh
$ time v32sim -r -q --max-frames=150 --frame-us=33333 --input='START@30,A@60-2990' bin/scroller.v32 </dev/null
real    0m5.02s
```

150 fotogramas en cinco segundos: 30 fotogramas por segundo. Un número más pequeño se ejecuta más rápido que el tiempo real, y `--frame-us=0` es lo mismo que `--fast`.

## Lo más rápido posible: --fast

`--fast` nunca duerme. Diez veces más fotogramas:

```sh
$ time v32sim -r -q --fast --max-frames=3000 --input='START@30,A@60-2990' bin/scroller.v32 </dev/null
real    0m7.00s
```

3000 fotogramas son 50 segundos de juego en la consola, hechos en 7 segundos, unas siete veces el tiempo real. Es una aceleración decepcionante para un juego que usa el 3 % de la CPU de la consola: la CPU de 3000 fotogramas son solo 24 millones de instrucciones. Algo distinto de la CPU tiene que estar llevándose el tiempo.

## En qué gasta v32sim su tiempo: --time-breakdown

`--time-breakdown` mide al propio v32sim. Al final de la ejecución dice cuántos microsegundos del tiempo de *tu* máquina tardó cada fotograma, repartidos entre las partes de la consola que se simulan:

```sh
$ v32sim -r -q --fast --max-frames=3000 --input='START@30,A@60-2990' \
    --time-breakdown --frame-log=flog.csv bin/scroller.v32 </dev/null
```

```text
[time] 2999 frames (first 0 skipped); v32sim's own wall-clock time per frame, microseconds (relative: not the DesktopEmulator's)
[time]                  mean        p95        max      share
[time] cpu_us           94.5      128.6      234.9       4.2%
[time] gpu_us         2166.4       11.9   614363.9      95.7%
[time] spu_us            1.6        2.5       21.2       0.1%
[time] output_us         0.3        0.3       15.0       0.0%
[time] sleep_us          0.0        0.1        0.3
[time] work_us        2262.8      141.7   614443.0
[time] late_us           0.0        0.0        0.0
```

| Línea | Qué es |
|---|---|
| `cpu_us` | ejecutar las instrucciones del programa |
| `gpu_us` | ejecutar las órdenes de la GPU y pintar el framebuffer |
| `spu_us` | el chip de sonido (v32sim no tiene audio en directo; esto es mantener su estado y, con `--audio`, mezclar las muestras) |
| `output_us` | escribir archivos de salida: estadísticas por fotograma, trazas, capturas |
| `sleep_us` | esperar a que se cumpla el tiempo del fotograma (0 con `--fast`) |
| `work_us` | todo salvo la espera: el coste real del fotograma |
| `late_us` | cuánto después de cumplirse su tiempo terminó un fotograma (solo en tiempo real) |

Son tiempos en tu máquina, no en la consola: no dicen nada sobre si el juego cabe en su presupuesto (eso es el capítulo 13), y cambian de una ejecución a otra.

La GPU se lleva el 96 % del tiempo. Y sin embargo su percentil 95 es de 12 microsegundos: casi ningún fotograma le cuesta nada, y unos pocos le cuestan muchísimo. `--frame-log=FILE` tiene los números de cada fotograma, con las mismas columnas; ordenados por `gpu_us`:

```sh
$ sort -t, -k3,3nr flog.csv | head -4
2408,74.3,614363.9,1.7,3.1,0.2,614443.0,0.0
2678,136.5,600386.8,2.0,2.3,0.2,600527.6,0.0
270,98.3,559207.1,1.4,2.6,0.1,559309.3,0.0
2116,91.1,527828.3,1.1,2.9,0.2,527923.3,0.0
$ awk -F, 'NR > 1 && $3 > 100000' flog.csv | wc -l
13
```

Trece fotogramas de 3000 tardaron más de una décima de segundo de GPU cada uno, y juntos son casi toda la ejecución.

## Pintado diferido

La razón está en cómo pinta v32sim. Nada lee el framebuffer mientras se ejecuta un juego: solo una captura o un estado guardado necesitan los píxeles. Así que v32sim no pinta una orden de dibujo cuando el programa la emite. La cuenta (los contadores del capítulo 13 siempre son exactos), la pone en una cola y pinta la cola cuando hacen falta los píxeles. Un borrado de pantalla con un color opaco hace invisible todo lo que estaba en cola antes que él, así que ahí la cola se vacía sin pintar. Un juego que borra la pantalla en cada fotograma solo se pinta cuando tomas una captura.

Starfall nunca borra la pantalla: en su lugar pinta su campo de estrellas sobre toda ella. Sus dibujos se amontonan en la cola, y cuando hay 16.384 esperando, v32sim los pinta todos de golpe. Con unos 80 dibujos por fotograma, eso ocurre aproximadamente cada 200 fotogramas, y cada vez pinta 16.384 dibujos, dos de ellos a pantalla completa por cada fotograma acumulado. Esos son los trece fotogramas lentos.

`--gpu-eager` desactiva la cola y pinta cada orden en cuanto se emite, como hace la consola:

```text
[time] cpu_us          113.0      160.5      420.6       4.9%
[time] gpu_us         2202.0     2508.6     4146.7      95.0%
```

El mismo total, repartido de forma uniforme: el trabajo es el mismo, y la ejecución tarda más o menos lo mismo (7,4 segundos). `--gpu-eager` da las mismas imágenes; existe para comparar, y para cronometrar el propio pintado. Para un juego que borra su pantalla, el pintado diferido es el gran ahorro; para Starfall, hay otro mayor.

## Turbo

`--turbo` es `--fast` más dos atajos para ejecuciones en las que nadie mira los píxeles ni el reloj. `--turbo=report` dice qué se ha saltado:

```sh
$ time v32sim -r -q --turbo=report --max-frames=3000 --input='START@30,A@60-2990' bin/scroller.v32 </dev/null
[turbo] fast-forwarded 0 spin-loop cycles, dropped 212992 queued GPU draws
real    0m0.37s
```

De 7 segundos a 0,37. Los atajos:

- **Una cola de la GPU llena se descarta, no se pinta.** Cuando se amontonan los 16.384 dibujos, turbo tira los más antiguos en lugar de pintarlos. El programa no puede notarlo: los contadores de dibujos, el presupuesto de píxeles, la consola de texto y las trazas de la GPU trabajan todos a partir de las órdenes, no de los píxeles. Solo una captura o un estado guardado pueden mostrar la diferencia, y avisan cuando podría haberla:

  ```text
  [screenshot] warning: --turbo skipped 212992 draws that did not fit the pending queue; the picture may be incomplete
  [screenshot] frame 2900: wrote tshot.png
  ```

  Aquí la imagen está completa de todos modos (es byte a byte la de `--fast`), porque Starfall pinta toda su pantalla en cada fotograma. En un programa que dibuja una vez y deja la imagen, faltarían los dibujos descartados.

- **Los bucles de espera activa se avanzan rápido.** Un programa que espera al siguiente fotograma sondeando (leyendo `TIM_FrameCounter` o un botón en un bucle) quema el resto de sus 250.000 ciclos vuelta a vuelta. Cuando turbo ve que un bucle se repite exactamente (los mismos registros, nada guardado que cambie algo, ningún puerto escrito, nada volátil leído), se salta vueltas enteras de una vez y ejecuta de verdad las últimas. El contador de ciclos y las cuentas de instrucciones avanzan como si se hubieran ejecutado todas las vueltas, y el fotograma termina en la misma instrucción. Starfall termina sus fotogramas con `wait`, así que no había nada que saltarse (`0 spin-loop cycles`). Un cartucho del compilador de C oficial, cuyo `end_frame()` es un `wait`, tampoco tiene ninguno; quien más gana es un programa con su propio bucle de sondeo.

El avance rápido se desactiva mientras algo vigila instrucciones concretas (puntos de ruptura, puntos de vigilancia, avance paso a paso, el perfilador del capítulo 13, `-v`), así que turbo nunca los falsea. El reloj nunca se toca: el contador de fotogramas, el contador de ciclos, la fecha y la hora avanzan como en una ejecución normal.

## Los mismos resultados en todos los modos

A ninguna de estas opciones se le permite cambiar lo que calcula el programa, y es fácil comprobarlo. Las últimas ocho palabras de RAM tras 3000 fotogramas, en turbo y en fast (`--dump=8`, capítulo 9):

```sh
$ v32sim -r -q --turbo --max-frames=3000 --input='START@30,A@60-2990' --dump=8 bin/scroller.v32 </dev/null | tr '\n' ' '
1 -1 2999 3700 1 1 0 0
$ v32sim -r -q --fast --max-frames=3000 --input='START@30,A@60-2990' --dump=8 bin/scroller.v32 </dev/null | tr '\n' ' '
1 -1 2999 3700 1 1 0 0
```

La misma RAM: el estado de Starfall (1, jugando), su propia cuenta de fotogramas (2999), la puntuación (3700), una vida restante, nivel 1. Las capturas del fotograma 250 tomadas en tiempo real, con `--fast`, con `--fast --gpu-eager` y con `--turbo` son archivos idénticos, y también lo son las estadísticas por fotograma. Las ejecuciones son repetibles (capítulo 12), así que cualquier diferencia sería un error de v32sim; las propias pruebas de turbo del proyecto comprueban exactamente esto.

Ni siquiera el reloj distingue los modos. La fecha y la hora de la consola parten del reloj de tu ordenador (o de `--fixed-clock`, capítulo 9) y luego avanzan con los fotogramas, 60 por segundo, en todos los modos: una ejecución de 3000 fotogramas ve pasar 50 segundos tanto si tardó 50 segundos como 7 o 0,37.

## Elegir un modo

```mermaid
flowchart TD
    q1{¿Necesita algo fuera de v32sim<br/>el ritmo de la consola?<br/>una persona escribiendo, un cliente TCP,<br/>un host v32dev externo} -->|sí| rt[tiempo real<br/>o --frame-us=N]
    q1 -->|no| q2{¿Necesitas todas las<br/>capturas completas, o<br/>estás cronometrando el pintado?}
    q2 -->|no| turbo[--turbo]
    q2 -->|sí| q3{¿Comparas con el<br/>pintado inmediato?}
    q3 -->|no| fast[--fast]
    q3 -->|sí| eager[--fast --gpu-eager]
```

En la práctica: `--fast` para las pruebas que toman capturas, `--turbo` para las ejecuciones largas que comprueban la RAM, los contadores o el código de salida, y tiempo real solo cuando hay una persona u otro programa al otro lado. Las pruebas del capítulo 12 usan `--fast` porque algunas comparan capturas; la prueba de humo podría usar `--turbo`.

## Resumen

| Para... | Usa |
|---|---|
| ejecutar a la velocidad de la consola | nada (es el valor por defecto), también en las sesiones |
| ejecutar más despacio o más deprisa que la consola | `--frame-us=N` (microsegundos por fotograma; 16666 es tiempo real) |
| ejecutar lo más rápido posible | `--fast` (`--frame-us=0`) |
| saltarse además el trabajo que nadie ve | `--turbo`, `--turbo=report` |
| pintar cada orden en el acto | `--gpu-eager` |
| ver en qué gasta v32sim su tiempo | `--time-breakdown`, `--frame-log=FILE` |
| comprobar que un modo no cambió nada | `--dump=N` o capturas, comparadas entre dos ejecuciones |

El capítulo 15 trata de la tarjeta de memoria: los archivos de tarjeta, una puntuación máxima que sobrevive al apagado y v32dev, que permite a un cartucho acceder a archivos y terminales del ordenador en el que se ejecuta.

---

← [13. Rendimiento](13-performance.es.md) · [Índice](README.es.md) · [15. La tarjeta de memoria y v32dev](15-the-memory-card-and-v32dev.es.md) →
