[English](16-language-aids-and-traces.md) | **Español** | [Français](16-language-aids-and-traces.fr.md)

# 16. Ayudas de lenguaje y trazas

Hasta ahora v32sim ha mostrado palabras: registros, RAM, puertos. El capítulo 7 añadió las líneas de código fuente y las variables de C. Este capítulo cubre el resto de lo que v32sim sabe sobre el lenguaje en que se escribió un cartucho, y formas de registrar una ejecución para estudiarla después.

- **Lua.** Un programa de v32lua guarda sus valores en un formato empaquetado, y sus cadenas y tablas en un montón (heap) que solo crece, salvo que el programa diga lo contrario. `-L lua` muestra los valores como valores de Lua, `--heap` sigue el montón fotograma a fotograma y un punto de vigilancia sobre el puntero del montón encuentra la línea que reserva memoria.
- **Símbolos de C.** El archivo de símbolos de v32cc, y qué hacer cuando no está junto al cartucho.
- **Trazas de la GPU y la SPU.** Todo lo que un programa escribe en los chips de vídeo y sonido, fotograma a fotograma, en un archivo que se puede volver a leer como texto.
- **Sonido.** Lo que reproduce el programa, mezclado en un archivo WAV.
- **V32TRACE.** La grabadora para cartuchos hechos por un traductor (GBtoV32, NEStoV32, ...): dónde se detuvo por un error un programa traducido, qué estaba haciendo y cómo reproducirlo.

Los programas:

- `hud` y `hud_arena`, en [`examples/hud/`](examples/hud/): dos copias de un marcador de puntuación en Lua, que se compilan con `make` allí.
- El Pong de la serie de v32as (`v32as/examples/pong`, compilado como en el capítulo 12), para las trazas. Los scripts están en [`examples/traces/`](examples/traces/).
- `gap`, en [`examples/v32trace/`](examples/v32trace/): un pequeño programa en ensamblador que se comporta como un cartucho traducido.
- `visits` del capítulo 15, para los símbolos de C.

> [!IMPORTANT]
> Las sesiones de Lua necesitan **v32lua `20261204-dev`** o posterior. Las versiones anteriores marcan el código del asignador del montón con la última línea de tu programa, así que una traza de llamadas (*backtrace*) tomada dentro de él nombra la línea equivocada (consulta [¿Quién lo reservó?](#quién-lo-reservó)).

## Contenido

- [El programa en Lua](#el-programa-en-lua)
- [Valores de Lua: -L lua](#valores-de-lua--l-lua)
- [El montón: --heap](#el-montón---heap)
- [¿Quién lo reservó?](#quién-lo-reservó)
- [Una arena](#una-arena)
- [Símbolos de C](#símbolos-de-c)
- [Trazas de la GPU y la SPU](#trazas-de-la-gpu-y-la-spu)
- [El sonido en un archivo WAV: --audio](#el-sonido-en-un-archivo-wav---audio)
- [V32TRACE: cartuchos de un traductor](#v32trace-cartuchos-de-un-traductor)
- [Resumen](#resumen)

## El programa en Lua

[`hud.lua`](examples/hud/hud.lua) es la línea de puntuación de un juego, y nada más:

```lua
--#title "HUD"
-- capítulo 16 de v32sim: una línea de puntuación, construida de nuevo en cada fotograma
score = 0
best  = { name = "ACE", points = 120 }

function game_loop()
    score = score + 1
    local text = "SCORE " .. score
    ioports.gpu.clear("black")
    print(8, 8, text)
    print(8, 32, "BEST " .. best.name)
end
```

Tiene un número global, una tabla global, una cadena local y dos concatenaciones de cadenas por fotograma. El [`Makefile`](examples/hud/Makefile) lo compila con información de depuración:

```sh
$ cd v32sim/examples/hud
$ make
v32lua -g --no-build-scripts -o obj/hud.asm hud.lua
v32as -g obj/hud.asm -o obj/hud.vbin
packrom obj/hud.xml -o bin/hud.v32
...
```

## Valores de Lua: -L lua

v32lua guarda cada valor de Lua en una palabra de 32 bits. Un número es un float sin más. Cualquier otro tipo de valor usa un patrón **NaN** de float que ningún cálculo produce: los bits altos dicen de qué tipo es, y los bits bajos contienen una dirección. Dos de esos patrones aparecen en este capítulo:

| Palabra | Valor de Lua |
|---|---|
| un float | un número |
| `0xFF8xxxxx` | una tabla en la dirección de RAM `xxxxx` |
| `0xFFCxxxxx` | una cadena en la dirección de RAM `xxxxx` |

Leídos como palabras en bruto, estos valores tienen poco sentido. Con `-L lua` (el modo de código fuente del capítulo 7, para Lua), v32sim los decodifica. [`sessions/values.cmd`](examples/hud/sessions/values.cmd) se detiene en la línea 10 en el segundo fotograma y echa un vistazo:

```text
$ v32sim -q --fast -L lua bin/hud.v32 < sessions/values.cmd
[break] 0x2000005A (hud.lua:10 in game_loop)
[breakpoint] triggered on 0x2000005A (hud.lua:10 in game_loop)
[breakpoint] triggered on 0x2000005A (hud.lua:10 in game_loop)
score = 2.0000    (lua, @0x0000007B, global)
best = table: 0x000095 {["name"] = "ACE", ["points"] = 120.0000}    (lua, @0x0000007C, global)
text = "SCORE 2"    (lua, BP-1)
text(0x003FFFED)/s: "SCORE 2"
text(0x003FFFED): 0xFFC000ED
best(0x0000007C)/x: 0xff800095
```

- `locals` lista las variables globales del programa y las locales de la función actual. Cada valor se muestra a la manera de Lua: el número como número, la tabla con su contenido, la cadena entre comillas. Al final de cada línea está dónde vive el valor: una global en una palabra fija de RAM, una local en la pila (`BP-1`).
- `print/s text` sigue la cadena.
- `print text` muestra la propia palabra: `0xFFC000ED`, una cadena en la dirección `0xED`.
- `x/x best` muestra `0xff800095`, una tabla en `0x95`.

Ambas direcciones están en la parte baja de la RAM, donde está el montón de v32lua. Ese montón es el tema de la sección siguiente.

> [!NOTE]
> Los números de Lua son floats, así que `score` es `2.0000`, no `2`. El programa imprimió `SCORE 2` porque el `tostring` de v32lua escribe un número entero sin decimales.

## El montón: --heap

Cada `..` de `hud.lua` crea una cadena nueva, y una cadena nueva ocupa espacio en el montón. Por defecto, el montón de v32lua es un **asignador por desplazamiento** (*bump allocator*): un puntero, guardado en la palabra 0 de la RAM, que sube cada vez que se reserva algo y nunca vuelve atrás. Es la forma más rápida de reservar memoria, y vale para un programa que construye sus cadenas una sola vez al principio. Un programa que construye una cadena nueva en cada fotograma usa más memoria en cada fotograma.

`--heap` imprime el estado del montón al final de cada fotograma:

```text
$ v32sim -r -q --fast --max-frames=600 --heap bin/hud.v32 < /dev/null
HEAP F2 ptr=0x000000ED used=88 peak=88 free=0 blocks=0
HEAP F3 ptr=0x000000FE used=105 peak=105 free=0 blocks=0
HEAP F4 ptr=0x0000010F used=122 peak=122 free=0 blocks=0
...
HEAP F600 ptr=0x00002CE5 used=11344 peak=11344 free=0 blocks=0
HEAP PEAK used=11344 ptr=0x00002CE5 frame=600
HEAP END ptr=0x00002CE5 used=11344 peak=11344 free=0 blocks=0 frame=600
```

`ptr` es el puntero del montón, `used` las palabras en uso, `peak` el máximo que llegó a estar en uso; `free` y `blocks` cuentan el espacio que se devolvió. Aquí se usan 17 palabras más en cada fotograma (88, 105, 122, ...), y no se devuelve nada. Eso son 11.344 palabras tras diez segundos y unos 3,7 millones tras una hora, que es casi toda la RAM. El juego se quedaría sin memoria al cabo de algo más de una hora.

La línea lleva primero el número de fotograma, para que `grep` y `awk` puedan seguir un número. `--heap` lee los nombres de las variables del montón de las líneas `%define` del `.asm` del programa, que encuentra donde encuentra los archivos de depuración (junto al cartucho, o en `obj/` como aquí); indica `--heap=PROG.asm` cuando está en otro sitio.

## ¿Quién lo reservó?

Con una cadena por fotograma es fácil adivinar adónde va la memoria. En un juego real no lo es, y el sitio donde mirar es allí donde se mueve el puntero del montón. Un punto de vigilancia sobre la palabra 0 de la RAM detiene el programa justo ahí. Importan dos detalles del capítulo 5:

- `watch 0x0` vigilaría un puerto de E/S, no la RAM, por la regla de los tres dígitos.
- Un punto de vigilancia simple se detendría en cada reserva.

Así que la sesión le da un nombre a la palabra y vigila cuándo supera un valor. [`sessions/leak.cmd`](examples/hud/sessions/leak.cmd):

```text
$ v32sim -q --fast bin/hud.v32 < sessions/leak.cmd
Watchpoint set: [0x00000000] > 0x00000200 (grown)
[wpoint] triggered: grown [0x00000000] > 0x00000200 (current: 0x00000205 vs 0x00000200)
#0  ?? [0x2000015E]
#1  ?? [0x2000133D]
#2  game_loop (hud.lua:11)  [0x200000B4]
#3  ?? [0x20000020]
#4  __boot (StubBios.asm:71)  [0x10000008]
#2  game_loop (hud.lua:11)  [0x200000B4]
11	    print(8, 32, "BEST " .. best.name)
      7	    score = score + 1
      8	    local text = "SCORE " .. score
      9	    ioports.gpu.clear("black")
     10	    print(8, 8, text)
=>   11	    print(8, 32, "BEST " .. best.name)
     12	end
```

Las órdenes fueron `label 0x00000000 heap_top`, `watch heap_top > 0x00000200 grown`, `continue`, `bt`, `frame 2` y `list`.

El puntero superó `0x200` en mitad de una reserva. La traza de llamadas tiene dos marcos sin nombre arriba y después la línea de Lua que pidió la memoria: la línea 11, `"BEST " .. best.name`. El nombre del mejor jugador no cambia nunca, y aun así esta línea construye la misma cadena otra vez en cada fotograma. La línea 8 hace lo mismo con la puntuación. Cualquiera de las dos líneas podría haber sido la que cruzó `0x200`; ejecuta la sesión con otro límite y puede detenerse en la otra.

Los dos marcos marcados con `??` son la biblioteca del entorno de ejecución de v32lua, que tiene etiquetas pero no líneas de código fuente. Para ponerles nombre, busca las direcciones en el archivo de símbolos que está junto a los archivos de depuración:

```sh
$ grep -E '^F,__(malloc_bump|strcat_alloc),' obj/hud.vbin.sym
F,__malloc_bump,0x2000014F,17,,
F,__strcat_alloc,0x20001336,11,,
```

`0x2000015E` está dentro de `__malloc_bump` (17 palabras desde `0x2000014F`) y `0x2000133D` dentro de `__strcat_alloc`: la concatenación pidió espacio al asignador.

> [!NOTE]
> Las versiones de v32lua anteriores a `20261204-dev` marcaban las instrucciones del asignador con la última línea del programa (aquí `hud.lua:12`), así que el marco `#0` mostraba `game_loop (hud.lua:12)` y parecía que `bt` tenía la misma función dos veces. El fallo se encontró mientras se escribía este capítulo. Si lo ves, actualiza v32lua.

## Una arena

v32lua tiene más de una salida. `--#gc arena` activa las **arenas**: `arena.mark()` anota el puntero del montón y `arena.release(m)` lo hace retroceder, liberando todo lo reservado desde entonces. [`hud_arena.lua`](examples/hud/hud_arena.lua) pone el trabajo de cada fotograma entre las dos:

```lua
--#gc arena
...
function game_loop()
    local m = arena.mark()
    score = score + 1
    local text = "SCORE " .. score
    ioports.gpu.clear("black")
    print(8, 8, text)
    print(8, 32, "BEST " .. best.name)
    arena.release(m)
end
```

```text
$ v32sim -r -q --fast --max-frames=600 --heap bin/hud_arena.v32 < /dev/null
HEAP F2 ptr=0x0000011F used=119 peak=136 free=0 blocks=0 floor=0x00000000 pin=0x00000000 depth=0 stack=-
HEAP F3 ptr=0x0000011F used=119 peak=136 free=0 blocks=0 floor=0x00000000 pin=0x00000000 depth=0 stack=-
...
HEAP F600 ptr=0x0000011F used=119 peak=138 free=0 blocks=0 floor=0x00000000 pin=0x00000000 depth=0 stack=-
HEAP PEAK used=138 ptr=0x00000132 frame=101
HEAP END ptr=0x0000011F used=119 peak=138 free=0 blocks=0 frame=600 floor=0x00000000 pin=0x00000000 depth=0 stack=-
```

`used` es el mismo al final de cada fotograma, porque cada fotograma devuelve lo que tomó. `peak` es lo que necesita un fotograma en su momento de más actividad. Crece una palabra dos veces: en el fotograma 11, cuando la puntuación llega a 10, y en el fotograma 101, cuando llega a 100, porque la cadena tiene un carácter más cada vez. `HEAP PEAK` nombra el fotograma en que ocurrió. La compilación con arena muestra también el estado de la propia arena: `floor` y `pin` (el punto más bajo al que puede volver un `release`) y `depth` (cuántas marcas hay abiertas). Un `depth` que no para de crecer indica un `mark` sin su `release`.

Otra salida es no construir la cadena en cada fotograma: crea `"BEST " .. best.name` una sola vez, fuera de `game_loop`, y construye el texto de la puntuación solo cuando la puntuación cambie. `--heap` te dice si un cambio así funcionó.

La tercera es el recolector de basura de v32lua, `--#gc marksweep` (v32lua `20261213-dev` y posteriores). `--heap` también funciona ahí, pero sigue `used - free`: una recolección convierte los bloques muertos en libres y `used` a menudo se queda donde estaba. La [serie de v32lua](../v32lua/13-memory-and-arenas.es.md#medir-el-montón) muestra las líneas alrededor de una recolección.

## Símbolos de C

Un programa en C compilado con `v32cc -g` tiene un archivo de depuración más, `NAME.asm.sym`, con sus variables globales y sus funciones (el capítulo 4 y el capítulo 7 lo usaron). v32sim lo lee, junto con los demás archivos de depuración, de al lado del cartucho y de `obj/` junto a él, la disposición que usan los Makefiles de la serie. Cuando el cartucho está en otro sitio, los nombres desaparecen:

```text
$ cp bin/visits.v32 /tmp/alone/ && cd /tmp/alone
$ printf 'run 5\nprint visits\nbt\nquit\n' | v32sim -q --fast visits.v32
[ERROR] unknown symbol 'visits' (a label of the debug files, or a C global from NAME.asm.sym; 'label 0xADDR NAME' defines one by hand)
#0  0x2000038A
#1  0x20000FA2
#2  0x20001694
```

Dos opciones los recuperan:

- **`--symbol-file=FILE`** lee los símbolos de datos de un archivo `.asm.sym` más. Las globales vuelven; las tablas de líneas no, así que `bt` sigue mostrando direcciones sin más.
- **`--debug-dir=DIR`** añade una carpeta donde buscar todos los archivos de depuración, así que vuelve todo:

```text
$ printf 'run 5\nprint visits\nbt\nquit\n' | v32sim -q --fast --debug-dir=$HOME/v32ref/v32sim/examples/visits/obj visits.v32
visits(0x00000004): 0xFFFFFFFF
#0  end_frame (time.h:177)
#1  storage_wait_ready (storage.h:395)  [0x20000FC7]
#2  main (visits.c:62)  [0x200016B3]
#3  ?? [0x20000004]
#4  __boot (StubBios.asm:71)  [0x10000008]
```

(`visits` vale -1 porque no había tarjeta: capítulo 15.) `--symbol-file` es para el caso en que solo tienes el archivo de símbolos, por ejemplo de una compilación cuyos otros archivos de depuración no se conservaron.

## Trazas de la GPU y la SPU

`--gpu-trace=FILE` registra cada valor que el programa escribe en un puerto de la GPU, y `--spu-trace=FILE` lo mismo para la SPU, con una marca al final de cada fotograma. Los archivos son binarios y compactos; `--trace-dump=FILE` imprime uno como texto, y no necesita ningún cartucho. El formato está en [TRACE-FORMAT](https://github.com/wedge1020/v32sim/blob/main/docs/TRACE-FORMAT.md) de v32sim.

[`examples/traces/record.sh`](examples/traces/record.sh) graba 400 fotogramas de Pong, con START pulsado en el fotograma 10:

```sh
$ cd v32sim/examples/traces
$ ./record.sh
$ ls -l out
-rw-r--r-- 1 user user 1316591 Dec  4 06:45 pong.gtr
-rw-r--r-- 1 user user    2290 Dec  4 06:45 pong.str
```

La orden que contiene es:

```sh
v32sim -r -q --fast --max-frames=400 --input='START@10' \
    --gpu-trace=out/pong.gtr --spu-trace=out/pong.str ../../../v32as/examples/pong/bin/pong.v32
```

El volcado de la traza de la SPU empieza con los sonidos que tiene el cartucho y sigue con las escrituras:

```text
$ v32sim --trace-dump=out/pong.str | grep -v '^F '
V32TRACE version 1 spu
N 3
S id=-1 length=105728 loop=0 start=0 end=105727
S id=0 length=3087 loop=0 start=0 end=3086
S id=1 length=2205 loop=0 start=0 end=2204
S id=2 length=19845 loop=0 start=0 end=19844
W 0x303 SPU_SelectedChannel = 0x00000000 (0)
W 0x309 SPU_ChannelAssignedSound = 0xFFFFFFFF (-1)
W 0x303 SPU_SelectedChannel = 0x00000001 (1)
W 0x300 SPU_Command = 0x00000032 (50)
W 0x309 SPU_ChannelAssignedSound = 0x00000002 (2)
W 0x302 SPU_SelectedSound = 0x00000002 (2)
W 0x305 SPU_SoundPlayWithLoop = 0x00000000 (0)
W 0x30A SPU_ChannelVolume = 0x3F800000 (1065353216)
W 0x30B SPU_ChannelSpeed = 0x3F800000 (1065353216)
W 0x300 SPU_Command = 0x00000030 (48)
...
E 400
```

Los tipos de registro:

| Registro | Significado |
|---|---|
| `N` | cuántos sonidos (SPU) o texturas (GPU) tiene el cartucho |
| `S` | un sonido: su número (-1 es el de la BIOS) y su longitud en muestras |
| `T` | una textura y su tamaño (traza de la GPU) |
| `W` | una escritura en un puerto: el puerto, su nombre, el valor |
| `F` | el final de un fotograma; las escrituras anteriores pertenecen a ese fotograma |
| `E` | el final de la ejecución |

El `grep -v` eliminó las 400 líneas `F`, así que en este listado se pierden los números de fotograma. Cada reproducción es el mismo grupo de escrituras: seleccionar un canal, detenerlo (orden 50), asignar un sonido, fijar el bucle, el volumen y la velocidad, reproducir (orden 48). Es la rutina `_sfx_play` de Pong, que usa los canales 1 a 15 por turnos.

Un volcado es texto, así que un pequeño script de `awk` puede responder a una pregunta sobre él. [`plays.awk`](examples/traces/plays.awk) imprime cada sonido reproducido, con su fotograma y su canal:

```text
$ v32sim --trace-dump=out/pong.str | awk -f plays.awk
frame 137: channel 1 plays sound 2; 
frame 316: channel 2 plays sound 1; 
frame 323: channel 3 plays sound 2; 
```

El sonido 2 es `SND_SCORE` y el sonido 1 `SND_WALL`, en el orden de las líneas `%sound` de `pong.asm`: nadie movió una pala, así que la pelota pasó de largo una en el fotograma 137, rebotó en una pared en el 316 y volvió a pasar en el 323. [`draws.awk`](examples/traces/draws.awk) hace lo mismo con la traza de la GPU: cuenta los borrados y los dibujos de cada fotograma e imprime solo los fotogramas en que cambian las cuentas:

```text
$ v32sim --trace-dump=out/pong.gtr | awk -f draws.awk
frame 0: 1 clears, 0 draws
frame 1: 1 clears, 76 draws
frame 11: 1 clears, 20 draws
```

El fotograma 0 es la BIOS, que borra la pantalla. La pantalla de título hace 76 dibujos por fotograma, el juego 20. El fotograma 11 es el primero después de START, que se mantuvo pulsado en el fotograma 10. Las cuentas salen de las escrituras en `GPU_Command` (16 es un borrado, de 17 a 20 los cuatro tipos de dibujo).

Lo que hace que una traza sea más que un registro es que se puede **reproducir** sin el programa: la traza contiene todo lo que se dijo a la GPU y a la SPU, así que una herramienta puede pasársela a la propia lógica de vídeo y sonido de la consola y medir su tiempo, o comparar dos ejecuciones escritura a escritura. Esa herramienta, `v32gpureplay`, es una de las herramientas oráculo del capítulo 17. Las trazas son también lo que hay que adjuntar a un informe de fallo sobre el dibujo o el sonido, ya que contienen el flujo exacto de órdenes.

> [!TIP]
> La traza de la GPU de una ejecución completa crece unos 3 KB por fotograma en Pong, y mucho más en un juego con cientos de dibujos. Graba solo los fotogramas que necesites: mantén `--max-frames` corto y usa `--input` para llegar rápido a la parte interesante.

## El sonido en un archivo WAV: --audio

La traza de la SPU dice lo que pidió el programa; **`--audio=FILE`** (requiere v32sim 20261224-dev o posterior) escribe cómo suena, mezclado como lo mezcla la consola, en un archivo WAV: 44100 Hz, estéreo de 16 bits, 735 muestras por fotograma. La misma ejecución de Pong:

```text
$ v32sim -r -q --fast --max-frames=400 --input='START@10' --audio=out/pong.wav \
      ../../../v32as/examples/pong/bin/pong.v32 < /dev/null
$ ls -l out/pong.wav
-rw-r--r-- 1 user user 1178984 Dec 24 16:43 out/pong.wav
```

Son 401 fotogramas de sonido, unos 6,7 segundos, escritos tan deprisa como corre `--fast`. Los tres sonidos de la traza están ahí, cada uno un fotograma después del que nombra la traza (137, 316, 323), porque el archivo empieza con un fotograma de silencio. Reprodúcelo con cualquier reproductor de audio, o compara dos archivos con `cmp` para comprobar que un cambio no ha alterado el sonido.

## V32TRACE: cartuchos de un traductor

Algunos cartuchos de Vircon32 no se escribieron para Vircon32 en absoluto. GBtoV32 y NEStoV32 **traducen** programas de Game Boy y NES a código de Vircon32. Un traductor trabaja bloque a bloque. Cada bloque del programa original (el «invitado», *guest*) se convierte en un bloque de código de Vircon32, y el traductor nombra ese bloque según la dirección del invitado de la que procede. Cuando encuentra algo que todavía no sabe traducir, por ejemplo un opcode que no admite o código que el juego escribe en la RAM, inserta una llamada a una **rutina de trampa** (*trap*). Esa rutina detiene el cartucho con un mensaje en la pantalla.

Cuando un jugador cae en una trampa, el autor del traductor necesita saber qué dirección del invitado era, qué llevó hasta allí y cómo hacer que vuelva a ocurrir. **V32TRACE** es la forma acordada de registrarlo. La especificación, [V32TRACE-SPEC](https://github.com/wedge1020/v32sim/blob/main/docs/V32TRACE-SPEC.md), la comparten los traductores, v32sim y un DesktopEmulator parcheado. El traductor escribe dos archivos junto al cartucho:

- **`<cart>.v32trace.meta`** dice qué etiquetas son trampas, cómo codifican las etiquetas de bloque las direcciones del invitado y qué palabras de RAM leer cuando salta una trampa.
- **`<cart>.labels.txt`** son las etiquetas del cartucho, una `0xADDRESS name` por línea.

`v32sim --v32trace=PREFIX` los lee, ejecuta el cartucho y escribe tres archivos: `PREFIX.traps.txt` (una línea por cada trampa distinta, para programas), `PREFIX.blocks.txt` (cada bloque del invitado que se ejecutó, para la cobertura) y `PREFIX.trace.txt` (un informe para personas).

### Un cartucho traducido de imitación

[`gap.asm`](examples/v32trace/gap.asm) se comporta como un cartucho traducido, escrito a mano. Su programa invitado cuenta fotogramas en la palabra de RAM `0x100`. El bucle principal es el bloque del invitado `0:0150`. Cuando se pulsa A pasa al bloque del invitado `0:0160`, que contiene un opcode que el «traductor» no supo manejar. Ese bloque guarda la dirección del opcode en el invitado en la palabra de RAM `0x101` y llama a la rutina de trampa:

```asm
_b0_0150:                           ; bloque del invitado 0:0150, el bucle principal
    mov   R0, [R6]
    iadd  R0, 1
    mov   [R6], R0
    in    R1, INP_GamepadButtonA
    igt   R1, 0
    jt    R1, _b0_0160
    wait
    jmp   _b0_0150

_b0_0160:                           ; bloque del invitado 0:0160: opcode DD en 0:0163, sin traducción
    mov   R0, 0x0163
    mov   [TRAP_PC], R0
    call  _trap_unknown_op
    jmp   _b0_0150

_trap_unknown_op:                   ; código del entorno de ejecución: una rutina de trampa
    wait
    jmp   _trap_unknown_op
```

Su [archivo meta](examples/v32trace/gap.v32trace.meta):

```text
format 2
arch demo
trap _trap_unknown_op
block _b%x_%x
capture trappc 101 1
capture frames 100 1 volatile
resume
```

| Línea | Significado |
|---|---|
| `trap _trap_unknown_op` | llegar a esta etiqueta es una trampa |
| `block _b%x_%x` | una etiqueta como `_b0_0160` inicia el bloque del invitado del banco 0, dirección `0160` (un patrón de `scanf`) |
| `capture trappc 101 1` | en una trampa, lee 1 palabra en la RAM `0x101` y llámala `trappc` |
| `capture frames 100 1 volatile` | lo mismo para el contador de fotogramas; `volatile` significa que cambia de un disparo a otro, así que dos disparos de la misma trampa en fotogramas distintos siguen contando como una sola trampa |
| `resume` | tras una trampa, reinicia el cartucho |

Un traductor real escribe también líneas `words` y `fnv1a`, que identifican la compilación. Si no coinciden con el cartucho, v32sim ignora el archivo meta. Así se evita que los archivos de una compilación antigua describan una nueva.

El archivo de etiquetas sale del archivo de símbolos que escribe v32as, y los dos archivos van junto al cartucho. [`trace.sh`](examples/v32trace/trace.sh) lo hace todo y graba una sesión en la que se pulsa A en el fotograma 100:

```sh
v32as -g --build-scripts=sh -o obj/gap.vbin gap.asm
NO_OPT=1 bash ./Make.sh >/dev/null
awk -F, '/^F,/{printf "%s %s\n",$3,$2}' obj/gap.vbin.sym > bin/gap.labels.txt
cp gap.v32trace.meta bin/
mkdir -p out
v32sim -r -q --fast --max-frames=400 --input='A@100-102' --v32trace=out/gap bin/gap.v32 </dev/null
```

```text
$ ./trace.sh
[v32trace] TRAP #1 at cart frame 100: trap
[v32trace] 1 distinct trap/event, 1 restart -> out/gap.traps.txt, out/gap.blocks.txt, out/gap.trace.txt
```

(Si el meta y las etiquetas no pueden estar junto al cartucho, `--v32trace-meta=FILE` y `--v32trace-labels=FILE` indican dónde están.)

### Los tres archivos

El archivo para programas:

```text
$ cat out/gap.traps.txt
# V32TRACE-traps 2 cart=gap.v32 fnv1a=46175B60 restarts=1
TRAP n=1 cartframe=100 count=1 arch=demo trappc=163 frames=65 trail=0:0150,0:0160 segstart=0 input=A@100-100
```

Una línea por cada trampa distinta, con:

- el fotograma del cartucho;
- cuántas veces se disparó;
- las capturas (`trappc=163`, la dirección del invitado, y `frames=65`, en hexadecimal como todas las capturas: el invitado había contado 101 fotogramas);
- el **rastro** (*trail*), los bloques del invitado que se ejecutaron en último lugar;
- **`input=`**: los botones desde el último reinicio (`segstart`), en la forma que acepta `--input`. `v32sim --input='A@100-100' bin/gap.v32` llega a la misma trampa.

El archivo de cobertura:

```text
$ cat out/gap.blocks.txt
# demo blocks that ran (bank:address in hex, instructions executed)
# cart=gap.v32 fnv1a=46175B60
0:0150 2717
0:0160 3
```

El informe, abreviado:

```text
$ head -40 out/gap.trace.txt
# V32TRACE report, spec 1
# Written by v32sim 20270101-release (V32TRACE, the DesktopEmulator recorder's layout). Send this whole file.
...
labels: gap.labels.txt (4 labels, 2 translated blocks)
frames: total=400 boot=1 cart=399
...
[events]
frame 100: TRAP #1: trap
frame 159: cartridge restarted after the trap (restart 1)
TRAP #1 at frame 100: trap arch=demo, seen 1 time
  capture trappc=163
  capture frames=65
  regs: R0=163 R1=1 R2=FB R3=0 R4=0 R5=0 R6=100 R7=0 R8=0 R9=0 R10=0 R11=0 R12=0 R13=0 R14=3FFFFD R15=3FFFEF
  demo block trail (oldest first): 0:0150 0:0160
  V32 transfer trail (last 12, oldest first):
    _b0_0150+10 -> _b0_0150
    ...
    _b0_0150+7 -> _b0_0160
...
[input]
# gamepad 1, cart frames 0-398. Replay with: v32sim --input=@this_file --max-frames=399 (+ the BIOS logo) cart.v32
# restarts at cart frames: 159
V32_INPUT=A@100-102
```

El informe tiene los registros en el momento de la trampa, los últimos saltos en términos de Vircon32, la entrada de toda la sesión (`--input=@out/gap.trace.txt` la reproduce) y las secciones `[perf]` y `[hot spots]`, que dejan fuera los fotogramas pasados en la trampa. Sesenta fotogramas después de la trampa, v32sim reinició el cartucho, como pedía `resume`, así que una sesión larga puede reunir varias trampas. Si la misma trampa vuelve tres veces seguidas, deja de reiniciar.

Un cartucho traducido puede perder fotogramas de la consola, así que los fotogramas de `input=` no son los del invitado. Una línea `inputclock ADDR` en el archivo meta nombra una palabra de RAM que cuenta los fotogramas del invitado, y `[input]` da entonces también los botones según ella: `V32_INPUT_CLOCK=` y, con la especificación 2.5 (requiere v32sim 20261213-dev o posterior), `V32_INPUT_READS=`, los fotogramas del invitado cuya lectura del mando cayó mientras se mantenía cada botón. Aquí esa palabra es el contador de fotogramas de `gap`:

```text
$ echo 'inputclock 100' >> bin/gap.v32trace.meta
$ v32sim -r -q --fast --max-frames=400 --input='A@100-102' --v32trace=out/clock bin/gap.v32 </dev/null
...
$ grep '^V32_INPUT' out/clock.trace.txt
V32_INPUT=A@100-102
V32_INPUT_CLOCK=A@101-101
V32_INPUT_READS=A@101-101
```

Un solo fotograma del invitado: dejó de contar cuando saltó la trampa. Desde esas mismas versiones, la sección `[perf]` enumera todas las rachas de fotogramas perdidos, sean cuantas sean.

La disposición del informe es la misma que la del DesktopEmulator parcheado, así que un jugador que cae en una trampa en el emulador y un desarrollador que la reproduce en v32sim envían el mismo tipo de archivo. Los programas deberían leer `traps.txt` y `blocks.txt`, cuyo formato fija la especificación; el informe es para personas.

## Resumen

| Para | Usa |
|---|---|
| ver los valores de Lua como Lua | `-L lua`, luego `locals`, `print/s` |
| leer a mano un valor de v32lua | un float es un número, `0xFF8xxxxx` una tabla, `0xFFCxxxxx` una cadena, en `xxxxx` |
| seguir el montón de v32lua | `--heap` (una línea por fotograma; `HEAP PEAK`, `HEAP END`) |
| encontrar la línea que reserva memoria | `label 0x00000000 heap_top`, `watch heap_top > LIMIT name`, `bt` |
| poner nombre a un marco del entorno de ejecución que aparece como `??` | busca su dirección en `obj/NAME.vbin.sym` |
| detener una fuga por fotograma | `--#gc arena` con `arena.mark()` / `arena.release()`, o construye la cadena una sola vez |
| nombres de C para un cartucho alejado de su compilación | `--debug-dir=DIR`, o `--symbol-file=NAME.asm.sym` solo para las globales |
| registrar lo que un programa le dice a la GPU y a la SPU | `--gpu-trace=FILE`, `--spu-trace=FILE` |
| escuchar cómo suena una ejecución | `--audio=FILE` |
| leer una traza | `--trace-dump=FILE`, luego `grep` y `awk` |
| registrar las trampas de un cartucho traducido | `--v32trace=PREFIX`, con los `.v32trace.meta` y `.labels.txt` del traductor |
| reproducir una trampa | el `input=` de `traps.txt` con `--input`, o `--input=@PREFIX.trace.txt` |

El capítulo 17 trata de las herramientas que rodean a v32sim: los scripts auxiliares, las herramientas oráculo construidas sobre la propia lógica de la consola (incluido el reproductor de trazas) y qué hacer cuando v32sim y el emulador no están de acuerdo.

---

← [15. La tarjeta de memoria y v32dev](15-the-memory-card-and-v32dev.es.md) · [Índice](README.es.md) · [17. La caja de herramientas y el oráculo](17-the-toolbox-and-the-oracle.es.md) →
