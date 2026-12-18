[English](15-the-memory-card-and-v32dev.md) | **Español** | [Français](15-the-memory-card-and-v32dev.fr.md)

# 15. La tarjeta de memoria y v32dev

La tarjeta de memoria es la única parte de una Vircon32 que sobrevive al apagado: 262.144 palabras que un juego puede leer y escribir como RAM, en `0x30000000`, cuando hay una tarjeta insertada. Los juegos guardan ahí puntuaciones máximas y partidas. El proyecto v32io le encontró un segundo uso: **v32dev** convierte el final de la tarjeta en un buzón a través del cual un cartucho habla con programas del ordenador que ejecuta el emulador, de modo que puede leer y escribir los archivos de ese ordenador y hablar con un terminal.

Este capítulo cubre las dos cosas. La primera mitad trata de la propia tarjeta: los archivos de tarjeta, el **Snake** de la serie de v32as, que guarda su mejor puntuación en la tarjeta, y qué ocurre cuando la tarjeta cambia con un juego en marcha. La segunda mitad trata de v32dev, con un pequeño cartucho en C, `visits`, y el host v32dev integrado en v32sim.

Los programas:

- Snake, de la serie de v32as (`v32as/examples/snake`, construido como en el capítulo 12). Sus sesiones están en [`examples/card/`](examples/card/) y se ejecutan desde ahí.
- `visits`, en [`examples/visits/`](examples/visits/): un programa de v32cc que usa la biblioteca v32dev de v32io. Su [`Makefile`](examples/visits/Makefile) lo construye; consulta [Construir visits](#construir-visits).

## Contenido

- [Archivos de tarjeta](#archivos-de-tarjeta)
- [La mejor puntuación de Snake](#la-mejor-puntuación-de-snake)
- [Cambiar la tarjeta con un juego en marcha](#cambiar-la-tarjeta-con-un-juego-en-marcha)
- [Qué es v32dev](#qué-es-v32dev)
- [Un cartucho que habla con su ordenador](#un-cartucho-que-habla-con-su-ordenador)
- [Construir visits](#construir-visits)
- [El host nativo: --v32dev-host](#el-host-nativo---v32dev-host)
- [Abrir un canal](#abrir-un-canal)
- [Mirar el buzón: dev y mailbox](#mirar-el-buzón-dev-y-mailbox)
- [Dejar en paz el archivo de tarjeta: V32DEV_SERVER](#dejar-en-paz-el-archivo-de-la-tarjeta-v32dev_server)
- [Otros hosts](#otros-hosts)
- [Resumen](#resumen)

## Archivos de tarjeta

Una tarjeta es un archivo: los ocho caracteres `V32-MEMC` y después las 262.144 palabras de la tarjeta, de cuatro bytes cada una, empezando por el byte menos significativo. Eso son 1.048.584 bytes. Una tarjeta en blanco son todo ceros tras la cabecera. El [`make_card.py`](../v32as/examples/ch14-data/make_card.py) de la serie de v32as escribe una:

```sh
$ cd v32sim/examples/card
$ python3 ../../../v32as/examples/ch14-data/make_card.py best500.memc
wrote best500.memc 1048584 bytes
```

`-M FILE` (`--memcfile=FILE`) la inserta. v32sim comprueba la cabecera y el tamaño, y después mantiene el archivo al día con la tarjeta, igual que el emulador: una escritura marca su página de 256 palabras, y las páginas marcadas se escriben en el archivo al final de cada fotograma. Una ejecución que falla conserva todo hasta su último fotograma completo. Un archivo de solo lectura se carga con un aviso y nunca se escribe.

Sin `-M` no hay tarjeta: `MEM_Connected` vale 0, y leer o escribir las direcciones de la tarjeta es un error de la CPU (capítulo 6). Un juego debe comprobar `MEM_Connected` antes de tocar la tarjeta.

## La mejor puntuación de Snake

Snake guarda dos cosas en la tarjeta: una firma de 20 palabras, el texto `V32AS SNAKE` rellenado con ceros, para reconocer su propia tarjeta, y su mejor puntuación en la palabra siguiente, `0x30000014`. Al arrancar, `_load_best` lee la mejor puntuación de una tarjeta que lleve la firma; cuando una partida la supera, `_save_best` escribe la firma y la nueva mejor puntuación.

El `snake/eat.cmd` del capítulo 12 juega una partida que puntúa 10. Ejecútalo con la tarjeta nueva y luego mira la tarjeta con [`best500.cmd`](examples/card/best500.cmd), que además le da una puntuación mejor que batir:

```sh
$ v32sim -q --fast -M best500.memc --input='START@10,UP@22-24' \
    -C ../tests/snake/eat.cmd ../../../v32as/examples/snake/bin/snake.v32 </dev/null
$ v32sim -q --fast -M best500.memc ../../../v32as/examples/snake/bin/snake.v32 < best500.cmd
```

```text
&card/s: "V32AS SNAKE"
card_best(0x30000014)/d: 10
card_best(0x30000014)/d: 500
```

Las direcciones de la tarjeta son memoria corriente para las órdenes de v32sim. `label` les da nombre, `print` las lee y `set` las escribe, y el cambio llega al archivo al final del fotograma siguiente, por eso el script ejecuta un fotograma tras el `set`. (`print/s` toma su valor como la *dirección* de una cadena, como explicaba el capítulo 4, así que la cadena del principio de la tarjeta es `&card`, no `card`).

El archivo también se puede leer sin v32sim. La firma es la primera palabra tras la cabecera; la mejor puntuación es la palabra 20, en el byte 8 + 20 × 4 = 88:

```sh
$ od -A d -t d4 -j 8 -N 96 best500.memc
0000008          86          51          50          65
0000024          83          32          83          78
0000040          65          75          69           0
0000056           0           0           0           0
*
0000088         500           0           0           0
0000104
```

`86 51 50 65` es `V32A`, un carácter por palabra. Una nueva ejecución de Snake con esta tarjeta empieza con una mejor puntuación de 500.

## Cambiar la tarjeta con un juego en marcha

El capítulo 8 mostró `load memc:FILE` y `unload memc`: sacar la tarjeta, o meter otra, con el juego en marcha. En la consola, un jugador puede hacer lo mismo entre dos partidas. Vale la pena probarlo, porque un juego que solo lee la tarjeta una vez puede llevarse una sorpresa.

[`swap.cmd`](examples/card/swap.cmd) arranca Snake sin tarjeta, mete la tarjeta con la mejor puntuación de 500 en el fotograma 5, tras el arranque, y juega la misma partida que antes:

```sh
$ cp best500.memc swap.memc
$ v32sim -q --fast --input='START@10,UP@22-24' ../../../v32as/examples/snake/bin/snake.v32 < swap.cmd
```

```text
best(0x0000000E)/d: 0
&card/s: "V32AS SNAKE"
card_best(0x30000014)/d: 500
state(0x0000000A)/d: 2
score(0x0000000D)/d: 10
best(0x0000000E)/d: 10
card_best(0x30000014)/d: 10
```

La partida termina con una puntuación de 10, que Snake tomó por una nueva mejor puntuación, porque la mejor que conocía era el 0 que leyó al arrancar, cuando no había tarjeta. Así que guardó 10 en la tarjeta, encima del 500 que había. **Se pierde una mejor puntuación de 500.** Snake solo lee la tarjeta al arrancar, y a partir de ahí confía en lo que leyó.

La corrección es un cambio pequeño en Snake: volver a leer la tarjeta al empezar una partida (llamar a `_load_best` desde `_new_game`), o hacer que `_save_best` compare con la puntuación de la tarjeta antes de escribir. La prueba de arriba, con `expect card_best == 500` al final, es la comprobación de esa corrección. Este tipo de error nunca aparece cuando la tarjeta está puesta desde el encendido hasta el apagado, que es como se hace la mayoría de las pruebas.

El caso contrario, sacar la tarjeta, es seguro en Snake: `_save_best` comprueba antes `MEM_Connected`, y en v32sim `unload memc` hace que dé falso en el acto:

```text
v32sim> unload memc
v32sim> print MEM_Connected
0x600/B: FALSE (MEM_Connected)
```

## Qué es v32dev

La consola no tiene archivos, ni red, ni terminal. v32dev, del [proyecto v32io](https://github.com/wedge1020/v32io), los añade sin cambiar la consola: reserva las **últimas 16.384 palabras de la tarjeta de memoria** como buzón, y un programa del ordenador, el **host**, lee y escribe esas mismas palabras. El buzón tiene una cabecera y cuatro **canales**. Cada canal tiene una parte del host y una parte del cartucho, con dos anillos, uno para cada sentido, y unas pocas palabras que dicen qué clase de dispositivo sirve ahí el host (un dispositivo de almacenamiento, una línea serie, un socket de red) y si cada lado está presente.

```mermaid
flowchart LR
    subgraph console [el cartucho]
        prog[programa<br/>serial.h, storage.h]
    end
    subgraph card [tarjeta de memoria, últimas 16384 palabras]
        hdr[cabecera] --- ch0[canal 0<br/>anillos] --- ch1[canal 1<br/>anillos] --- ch23[canales 2, 3]
    end
    subgraph host [el host]
        dev0[serie: un terminal,<br/>un archivo, un puerto TCP]
        dev1[almacenamiento: un archivo<br/>como disco]
    end
    prog <--> ch0
    prog <--> ch1
    ch0 <--> dev0
    ch1 <--> dev1
```

El host puede ser una de tres cosas: `v32dev.py serve`, un programa en Python del proyecto v32io que trabaja sobre el *archivo* de la tarjeta mientras se ejecuta un emulador; un emulador oficial parcheado con un servidor integrado; o el **host nativo** propio de v32sim, que trabaja directamente sobre la memoria de la tarjeta. Este capítulo usa el último.

El lado del cartucho es una biblioteca de C de v32io, `lib/v32dev/`: `v32dev.h` para el buzón, `storage.h` para un dispositivo de bloques (leer y escribir sectores del archivo del host) y `serial.h` para un flujo de palabras (un terminal). Las páginas de manual de la biblioteca y el `docs/v32dev/PROTOCOL.md` de v32io son la referencia. Este capítulo usa v32io `20261105-dev`.

## Un cartucho que habla con su ordenador

[`visits.c`](examples/visits/visits.c) usa dos canales. En el canal 1 espera un dispositivo de almacenamiento, en el que la palabra 0 del archivo del host cuenta las visitas: la lee, le suma uno y la vuelve a escribir. En el canal 0 espera un dispositivo serie: envía un saludo y luego devuelve cada palabra que recibe, en mayúsculas, hasta que el host cuelga. La pantalla muestra el número de visita y cuántas líneas ha devuelto.

La parte del almacenamiento:

```c
    if (storage_wait_ready (&disk, 60))
    {
        count[0] = 0;
        storage_read_words  (&disk, 0, count, 1);
        count[0] = count[0] + 1;
        storage_write_words (&disk, 0, count, 1);
        storage_flush       (&disk);
        visits   = count[0];
    }
```

`storage_wait_ready` termina fotogramas hasta que el host ha respondido (como mucho 60 aquí). Las lecturas y escrituras esperan sus respuestas de la misma manera: cada una es una petición a través de los anillos, y el host responde al final de un fotograma. Luego la parte serie, una vez por fotograma:

```c
    while (true)
    {
        draw ();
        end_frame ();
        serial_probe  (&term);
        storage_probe (&disk);
        ...
        c = serial_getc (&term);
        while (c >= 0)
        {
            ...                          // mayúsculas, contar las líneas
            serial_putc (&term, c);
            c = serial_getc (&term);
        }

        // el host ha colgado, y se ha leído todo lo que envió
        hung_up = serial_hup (&term);
    }
```

La biblioteca quiere que se llame a `serial_probe` (y a `storage_probe`) una vez en cada fotograma: así es como se entera de un host que llega o se va.

## Construir visits

Las cabeceras tienen que estar en la ruta de inclusión de v32cc. El `make sysinstall COMPONENTS=v32dev` de v32io las instala en la carpeta `include` de las DevTools, donde las busca el Makefile; si en cambio tienes una copia del proyecto v32io, apunta `V32IO` a ella:

```sh
$ cd v32sim/examples/visits
$ make V32IO=~/src/v32io
v32cc -g -I /home/you/src/v32io/lib/v32dev visits.c -o obj/visits.asm --rom-xml obj/visits.xml --no-build-scripts
v32as -g obj/visits.asm
packrom obj/visits.xml -o bin/visits.v32
```

(`make examples` en la raíz de v32ref también lo construye, con `V32IO` en el entorno si las cabeceras no están instaladas). Sin tarjeta, o con tarjeta pero sin host, el programa lo dice:

![visits sin dispositivos: "no storage device on channel 1", "no serial device on channel 0"](images/ch15-visits-nodevices.png)

## El host nativo: --v32dev-host

`--v32dev-host=N=SPEC` sirve el canal N con un dispositivo propio de v32sim, desde el primer fotograma. Necesita una tarjeta (`-M`) que pueda convertir en buzón: una en blanco se formatea la primera vez, como lo haría `v32dev.py format`. Una tarjeta cuyos últimos 64 KiB contienen otros datos se rechaza, salvo que se pase `--v32dev-host-force`.

```sh
$ python3 ../../../v32as/examples/ch14-data/make_card.py card.memc
$ v32sim -r -q --fast --max-frames=300 -M card.memc \
    --v32dev-host=0=serial:stdio,in=typed.txt,hangup \
    --v32dev-host=1=storage:disk.bin,create=8 bin/visits.v32 </dev/null
hello from vircon32, visit 1
HELLO THERE
SECOND LINE
$ v32sim -r -q --fast --max-frames=300 -M card.memc \
    --v32dev-host=0=serial:stdio,in=typed.txt,hangup \
    --v32dev-host=1=storage:disk.bin,create=8 bin/visits.v32 </dev/null
hello from vircon32, visit 2
HELLO THERE
SECOND LINE
$ od -A d -t d4 -N 16 disk.bin
0000000           2           0           0           0
0000016
```

![visits tras su tercera ejecución: número de visita 3, 2 líneas devueltas, el host ha colgado](images/ch15-visits.png)

El canal 0 es un terminal: lo que escribe el programa va a la salida estándar (los 8 bits bajos de cada palabra), y lo que lee viene de [`typed.txt`](examples/visits/typed.txt); `hangup` cuelga una vez entregado el archivo, lo que termina el bucle del programa. El canal 1 es el archivo `disk.bin` como disco: `create=8` le da 8 sectores de longitud si todavía no existe, y la segunda ejecución encontró la cuenta de la primera.

Los dispositivos:

| SPEC | Dispositivo |
|---|---|
| `storage:FILE` | el archivo como dispositivo de bloques: sectores de 128 palabras, 4 bytes por palabra |
| `storage:FILE,bytes` | un byte del archivo por palabra, sectores de 512 palabras (para archivos de texto) |
| `...,ro` / `...,sector=N` / `...,create=S` | solo lectura; otro tamaño de sector; crear el archivo con S sectores |
| `serial:stdio` | la salida estándar; la entrada viene de la entrada estándar en una ejecución desatendida (`-r`), y su final es un cuelgue |
| `serial:echo[,hup=N]` | lo que escribe el programa le vuelve (cuelga tras N palabras) |
| `serial:tcp=PORT` | un puerto TCP en 127.0.0.1, para un cliente cada vez (`nc 127.0.0.1 PORT`) |
| `...,in=FILE`, `...,out=FILE`, `...,hangup` | añadidos de v32sim: pasar FILE al programa, copiar su salida a FILE, colgar cuando se ha entregado `in=` |

El host nativo responde al final de cada fotograma, sin ningún reloj de por medio, así que una ejecución con él es **repetible**: la misma tarjeta, el mismo archivo y la misma entrada dan el mismo resultado, byte a byte. Eso lo convierte en el host para las pruebas. `save` y `restore` (capítulo 8) también conservan su estado, colas y contadores incluidos.

## Abrir un canal

Un canal tiene dos extremos, y cualquiera de ellos puede aparecer y desaparecer: el host se puede reiniciar, el programa se puede reiniciar. Por eso el protocolo empieza cada conversación desde limpio. Cuando el programa **abre** un canal (en `serial_wait_ready`, la primera vez que ve el host preparado), tira lo que quedara en los anillos y se lo comunica al host incrementando su número de sesión. El host, al ver la nueva sesión, tira lo que aún guardaba para la anterior.

[`sessions/look.cmd`](examples/visits/sessions/look.cmd) lo muestra, con una tarjeta nueva. (En una sesión, la entrada estándar es el archivo de órdenes, así que la entrada del terminal solo viene de `in=`).

```sh
$ v32sim -q --fast -M card.memc --v32dev-host=0=serial:stdio,in=typed.txt \
    --v32dev-host=1=storage:disk.bin,create=8 bin/visits.v32 < sessions/look.cmd
```

```text
channel 0: serial (char kind 1), host attached, program closed, session 838860801/0, h2c(head=24 tail=0) c2h(head=0 tail=0) [native]
channel 1: storage (block kind 1), host attached, program closed, session 838860802/0, h2c(head=0 tail=0) c2h(head=0 tail=0) [native]
...
hello from vircon32, visit 1
HELLO THERE
SECOND LINE
channel 0: serial (char kind 1), host attached, program open, session 838860801/1, h2c(head=48 tail=48) c2h(head=53 tail=53) [native]
channel 1: storage (block kind 1), host attached, program open, session 838860802/1, h2c(head=272 tail=272) c2h(head=146 tail=146) [native]
```

Antes del primer fotograma, el host ya ha puesto los 24 caracteres de `typed.txt` en el anillo del canal 0 hacia el programa (`h2c`, head 24, tail 0), pero el programa no ha abierto el canal. Cuando lo hace, esos 24 se tiran, y `in=` se vuelve a pasar para la nueva sesión: tras diez fotogramas el host ha enviado 48 palabras en total, y el programa las ha leído todas (head = tail = 48). Del programa ha recibido 53: las 29 del saludo y 24 devueltas.

Dos consecuencias, con las que nos topamos las dos al escribir `visits`:

> [!IMPORTANT]
> **La entrada que llega antes de que el programa abra el canal se pierde.** `serial:stdio` lee la entrada estándar en cuanto puede. Redirigida desde un archivo, el archivo entero llega en el primer fotograma, se tira cuando el programa abre el canal, y el final del archivo cuelga:
>
> ```text
> $ v32sim -r -q --fast --max-frames=300 -M card.memc --v32dev-host=0=serial:stdio \
>     --v32dev-host=1=storage:disk.bin bin/visits.v32 < typed.txt
> hello from vircon32, visit 2
> ```
>
> No vuelve ninguna línea. `v32dev.py serve` se comporta igual. Usa `in=FILE`, que se vuelve a pasar en cada apertura, o una persona o un programa que envíe su entrada más tarde (`(sleep 1; cat typed.txt) | v32sim ...` funciona, en tiempo real).

> [!IMPORTANT]
> **Comprueba si se ha colgado solo después de que el host haya visto la apertura.** El host se entera de la nueva sesión del programa al final del fotograma, así que en el fotograma en que el programa abre el canal todavía ve el estado de la conversación anterior. Una primera versión de `visits` llamaba a `serial_hup` justo después de `serial_wait_ready`. En una ejecución con `hangup` (donde la conversación anterior había terminado con un cuelgue), veía ese cuelgue obsoleto y se detenía antes de que el host pudiera enviar nada. El bucle de arriba llama a `end_frame` antes de leer o comprobar nada.

## Mirar el buzón: dev y mailbox

`dev` (o `dev info`) lista los cuatro canales, una línea cada uno: el tipo de dispositivo, si el host y el programa están presentes, los dos números de sesión (host/programa) y los índices de los búferes circulares. `mailbox N` muestra un canal en detalle:

```text
Memory card 'card.memc'
  file    : open, read-write
  saving  : up to date, 6 flushes, 1792 words written
  mailbox : LIVE  emulator heartbeat 11, host area read 11 times, host changed it 0 times
  ch1  block:storage (type 0x01000001)  host ALIVE (beat 12, quiet 0 frames, session 838860802)
      program: open (session 1)   status host [READY ] program [-]
      host->program  head 272 tail 272: 0 words waiting
      program->host  head 146 tail 146: 0 words waiting
      native host: storage 'disk.bin', sector 128 words, 8 sectors, read 2 write 1 flush 1 bad 0
      host descriptor: 80 8 0 F 0 0 0 0
      program request: 0 0 0 0 0 0 0 0
```

La línea del host nativo cuenta las peticiones: dos lecturas, una escritura, un vaciado (*flush*). `storage_read_words` leyó el sector 0; `storage_write_words`, que solo cambia una palabra del sector, lo volvió a leer para escribir las otras 127 sin cambios. El descriptor del host es la geometría del dispositivo, en hexadecimal: 0x80 = 128 palabras por sector, 8 sectores, sin indicadores, 15 sectores como máximo por petición. Las palabras que esperan en un búfer circular se listan después de estas líneas, y en un canal serie también como texto, que es la forma más rápida de ver lo que un programa ha enviado y el otro lado todavía no ha leído.

En una tarjeta que no es un buzón, `mailbox` lo dice (`mailbox : none (no v32dev header on the card)`), y `dev` sugiere `dev format`. Las demás formas cambian el host mientras el programa se ejecuta:

| Orden | Qué hace |
|---|---|
| `dev format [force] [N=TYPE ...]` | convierte ahora la tarjeta en un buzón (`force` por encima de otros datos), con tipos de canal para un host externo |
| `dev attach N SPEC` | atiende el canal N con un dispositivo nuevo |
| `dev detach N` | retira el dispositivo: el programa ve que el host se va |
| `dev swap N SPEC` | pone otro dispositivo en su lugar: el programa ve una sesión nueva, como un disco cambiado |

`dev detach` y `dev swap` sirven para comprobar que un programa se las arregla con un host que desaparece, algo que en una instalación real ocurre cada vez que alguien detiene `v32dev.py`.

## Dejar en paz el archivo de la tarjeta: V32DEV_SERVER

`--v32dev-host` escribe el buzón en el archivo de la tarjeta, así que después la tarjeta es una tarjeta v32dev. El emulador parcheado del proyecto v32io tiene otra forma: un servidor que pone el buzón solo en memoria, configurado mediante variables de entorno. v32sim lee las mismas, así que una sola configuración sirve para ambos:

```sh
$ V32DEV_SERVER=1 V32DEV_CH0=serial:stdio,in=typed.txt,hangup V32DEV_CH1=storage:disk.bin \
    v32sim -r -q --fast --max-frames=200 -M plain.memc bin/visits.v32 </dev/null
hello from vircon32, visit 4
HELLO THERE
SECOND LINE
$ cmp plain.memc plain0.memc && echo "card file unchanged"
card file unchanged
```

(`plain0.memc` es una copia de la tarjeta en blanco de antes de la ejecución.) Con `V32DEV_SERVER` activado, el programa ve un buzón vivo, pero nada de él llega nunca al archivo, y las partidas guardadas del propio juego en el resto de la tarjeta se escriben como siempre. Las opciones `--v32dev-host` siguen funcionando y tienen prioridad sobre `V32DEV_CHN` para su canal. `V32DEV_DISABLE=1` hace lo contrario: la tarjeta sigue siendo una tarjeta normal y no arranca ningún host.

## Otros hosts

Con un **host externo**, `v32dev.py serve card.memc --ch1 storage:disk.bin` en otra terminal, v32sim lee la parte del buzón que corresponde al host desde el archivo de la tarjeta al principio de cada fotograma. Ese host mantiene un latido según el reloj de pared, así que ejecuta en tiempo real (capítulo 14) y cuenta con que una ejecución no sea repetible: cuándo responde el host depende de la temporización de los dos programas. `--v32dev-doorbell[=MS]` hace que v32sim dé al host unos milisegundos para responder a cada petición en el acto, en lugar de en el siguiente fotograma, para programas que hacen muchas peticiones pequeñas. La sección *Memory Card and v32dev* del README de v32sim tiene los detalles. Para las pruebas, prefiere el host nativo.

## Resumen

| Para... | Usa |
|---|---|
| crear una tarjeta en blanco | `make_card.py FILE` (`V32-MEMC` + 262.144 palabras a cero) |
| insertar una tarjeta | `-M FILE`; los cambios llegan al archivo al final de cada fotograma |
| leer o cambiar la tarjeta | `label`, `print`, `set` en `0x30000000` y siguientes; `od -j 8` sobre el archivo |
| cambiar de tarjeta mientras corre un juego | `load memc:FILE`, `unload memc` |
| atender dispositivos v32dev | `-M card --v32dev-host=N=storage:FILE` o `=serial:stdio\|echo\|tcp=PORT` |
| alimentar un canal serie | `in=FILE[,hangup]`, no una entrada estándar redirigida |
| ver el buzón | `dev`, `mailbox N` |
| cambiar dispositivos durante la ejecución | `dev attach`, `dev detach`, `dev swap` |
| mantener v32dev fuera del archivo de la tarjeta | `V32DEV_SERVER=1`, `V32DEV_CH0`..`V32DEV_CH3` |

El capítulo 16 trata de las ayudas de lenguaje: lo que v32sim sabe de los cartuchos escritos en Lua y C, el montón (heap) de v32lua y cómo registrar lo que un programa envía a la GPU y a la SPU.

---

← [14. Velocidad](14-speed.es.md) · [Índice](README.es.md) · [16. Ayudas de lenguaje y trazas](16-language-aids-and-traces.es.md) →
