[English](03-hello-world.md) | **Español** | [Français](03-hello-world.fr.md)

# 3. Hola, mundo

En este capítulo construyes cuatro cartuchos pequeños, cada uno un poco más completo que el anterior, y sigues el primero a través de toda la cadena de herramientas **a mano**: lo ensamblas, escribes tú mismo la definición XML del cartucho, lo empaquetas y examinas cada archivo que sale. Después dejas que `v32as` haga el papeleo (`--rom-xml` y luego `--build-scripts`) y sigues con los demás: texto dibujado con la fuente integrada de la consola, un cuadrado que mueves con la cruceta y un sprite a partir de una imagen PNG.

Necesitas las herramientas del [capítulo 2](02-installing.es.md), con la [lista de comprobación](02-installing.es.md#comprueba-tu-instalación) superada. Leerás algo de ensamblador antes de que el capítulo [4](04-assembly-essentials.es.md) lo haya explicado como es debido: cada instrucción se explica donde aparece por primera vez, y el capítulo 4 reúne las ideas.

Los fuentes terminados están en [examples/hello/](examples/hello/); los listados de abajo son los programas completos. Se compilaron y ejecutaron con `v32sim`, y de él salen las capturas de pantalla.

## Contenido

- [Prepara una carpeta](#prepara-una-carpeta)
- [Un primer programa: borrar la pantalla](#un-primer-programa-borrar-la-pantalla)
  - [El programa, línea a línea](#el-programa-línea-a-línea)
  - [Ensámblalo](#ensámblalo)
  - [Dentro del archivo .vbin](#dentro-del-archivo-vbin)
  - [Un listado con -T](#un-listado-con--t)
  - [La definición de ROM, a mano](#la-definición-de-rom-a-mano)
  - [Empaquétalo](#empaquétalo)
  - [El archivo del cartucho](#el-archivo-del-cartucho)
  - [Ejecútalo](#ejecútalo)
  - [Deja que v32as escriba el XML](#deja-que-v32as-escriba-el-xml)
  - [Deja que v32as escriba el script de compilación](#deja-que-v32as-escriba-el-script-de-compilación)
- [Texto con la fuente de la BIOS](#texto-con-la-fuente-de-la-bios)
- [Mover un cuadrado con el mando](#mover-un-cuadrado-con-el-mando)
- [Añadir una textura](#añadir-una-textura)
- [Siguientes pasos](#siguientes-pasos)

## Prepara una carpeta

Todo lo de este capítulo ocurre en una carpeta, con los fuentes en ella y todo lo que generan las herramientas guardado en dos carpetas a su lado: **`obj/`** para los productos intermedios (el `.vbin`, el XML, las texturas y los sonidos convertidos) y **`bin/`** para el cartucho terminado. Limpiar se reduce entonces a `rm -rf bin obj`. (El [capítulo 5](05-build-pipeline.es.md#organización-de-proyectos) trata esta y otras estructuras). Los programas de este capítulo comparten tres pequeños archivos de inclusión que residen en [examples/lib/](examples/lib/README.es.md); la forma más sencilla de seguir el capítulo es trabajar dentro de una copia del árbol `examples`, en su carpeta `hello`:

```sh
cd examples/hello
```

El primer programa no incluye nada, así que también podrías escribirlo en una carpeta vacía.

## Un primer programa: borrar la pantalla

El cartucho más pequeño que hace algo visible: llena la pantalla de un color. Crea `clear.asm` (o abre [examples/hello/clear.asm](examples/hello/clear.asm)):

```asm
; clear.asm: el cartucho útil más pequeño, una pantalla de un solo color
;
; No se incluye nada: los nombres de los puertos (GPU_ClearColor, GPU_Command, ...)
; y GPUCommand_ClearScreen los conoce el propio ensamblador.
;
; Las dos líneas siguientes describen el cartucho. No cambian nada del programa;
; v32as solo las lee cuando se le pide la definición de ROM (--rom-xml).
%title   "Clear"
%version 1.0

_main:
    mov   R0, 0xFF400000            ; color 0xAABBGGRR: opaco, azul = 0x40
    out   GPU_ClearColor, R0        ; lo guarda como "el color de borrado"

_frame:
    out   GPU_Command, GPUCommand_ClearScreen   ; llena la pantalla con él
    wait                            ; se detiene hasta que empieza el siguiente fotograma
    jmp   _frame                    ; y vuelve a hacerlo todo
```

### El programa, línea a línea

- **Los comentarios** empiezan por `;` y llegan hasta el final de la línea.
- **`%title` y `%version`** empiezan por `%`, así que son *directivas para el preprocesador del ensamblador*, no instrucciones: no producen código. Dicen cómo se llama este cartucho. Ignóralas hasta [Deja que v32as escriba el XML](#deja-que-v32as-escriba-el-xml). (El `assemble` oficial las rechaza: `unsupported preprocessor directive "title"`. Son una extensión de `v32as`).
- **`_main:`** es una *etiqueta*: un nombre para un lugar del programa. Las etiquetas empiezan por un guion bajo y, donde se definen, terminan con dos puntos. `_main` no tiene nada de especial para la CPU; la CPU empieza en la primera palabra del programa, esté donde esté. Es una convención para indicar "donde empieza el programa", y una primera etiqueta ahí hace el código más fácil de leer.
- **`mov R0, 0xFF400000`** copia el número `0xFF400000` en el registro `R0`. La CPU tiene 16 registros generales, de `R0` a `R15`; piensa en ellos como las variables propias de la CPU. El número es un *color*: la GPU lee los colores como `0xAABBGGRR`, cuatro bytes para alfa (opacidad), azul, verde y rojo. Un alfa `FF` es totalmente opaco, `40` es un azul oscuro y el resto es cero. (El hexadecimal, `0x...`, es como se escriben los patrones de bits).
- **`out GPU_ClearColor, R0`** escribe `R0` en un *puerto de E/S*. Un puerto es un conector numerado de la consola a través del cual la CPU se comunica con sus otros chips. `GPU_ClearColor` es un nombre para el número del puerto "color de borrado" de la GPU; el ensamblador conoce todos los nombres de los puertos. Escribir aquí solo *recuerda* el color; no dibuja nada.
- **`_frame:`** otra etiqueta, el principio del bucle de cada fotograma.
- **`out GPU_Command, GPUCommand_ClearScreen`** escribe un *comando* en el puerto de comandos de la GPU. `GPUCommand_ClearScreen` es una constante que nombra el comando número `0x10`. Así se hace casi todo en esta consola: preparas valores en los puertos y luego escribes el comando que los usa. La pantalla se llena con el color de borrado.
- **`wait`** detiene la CPU hasta que empieza el siguiente fotograma. La consola funciona a 60 fotogramas por segundo, así que todo lo que hay entre dos `wait` es el trabajo de un fotograma. Sin él, el bucle giraría tan rápido como pudiera y la imagen no se mostraría a un ritmo constante. (El capítulo [7](07-game-loop-and-timing.es.md) trata de esto).
- **`jmp _frame`** salta de vuelta a la etiqueta. El programa nunca termina, igual que un juego.

Fíjate en lo que falta: ningún `main` al que algo llame, ninguna preparación, ninguna biblioteca. La BIOS terminó su logotipo y saltó a la primera instrucción de tu cartucho.

### Ensámblalo

```sh
v32as -o obj/clear.vbin clear.asm
ls -l obj/clear.vbin
```

```text
-rw-r--r-- 1 root root 44 Nov 28 14:40 obj/clear.vbin
```

`v32as` no imprime nada cuando todo va bien. `-o` nombra la salida (sin él, el archivo sería `clear.vbin` junto al fuente); `v32as` crea la carpeta `obj/` si no existe. Un *VBIN* es "el programa ensamblado" y nada más: ni texturas ni título. Ocupa 44 bytes: once palabras de 32 bits.

> [!TIP]
> Para comprobar que no ha pasado nada especial, pídele el mismo archivo al ensamblador oficial. `v32as` escribe los mismos bytes que `assemble`, pero `assemble` no sabe leer las dos líneas con `%`, así que quítalas primero:
>
> ```sh
> grep -v '^%' clear.asm > pure.asm
> assemble pure.asm -o official.vbin
> cmp official.vbin obj/clear.vbin && echo identical
> ```
>
> ```text
> identical
> ```

### Dentro del archivo .vbin

Mira las palabras, de cuatro bytes cada una, con `od`:

```sh
od -A d -t x4 obj/clear.vbin
```

```text
0000000 2d323356 4e494256 00000008 4e000000
0000016 ff400000 60000202 62000200 00000010
0000032 04000000 0a000000 20000003
0000044
```

(`od` imprime cada palabra de 32 bits con el byte menos significativo primero; la primera palabra, `2d323356`, son los bytes `56 33 32 2d` = `V32-`). Interpretándolo:

| Palabras | Valor | Significado |
|---|---|---|
| 1-2 | `2d323356 4e494256` | el texto `V32-VBIN`: una firma |
| 3 | `00000008` | el número de palabras de programa que siguen: 8 |
| 4... | `4e000000 ff400000` | `mov R0, 0xFF400000`: una palabra de instrucción y luego su constante (el *inmediato*) |
|  | `60000202` | `out GPU_ClearColor, R0` |
|  | `62000200 00000010` | `out GPU_Command, GPUCommand_ClearScreen`: instrucción e inmediato `0x10` |
|  | `04000000` | `wait` |
|  | `0a000000 20000003` | `jmp _frame`: instrucción e inmediato, la *dirección* de `_frame` |

Así que una instrucción es **una palabra, o dos si tiene una constante** (un inmediato), y el programa no es más que esas palabras en orden. La dirección de la última línea, `0x20000003`, es la dirección de `_frame`: la memoria del cartucho empieza en `0x20000000`, `mov` ocupa las palabras 0 y 1, `out GPU_ClearColor, R0` la palabra 2, así que `_frame` está en la palabra 3. *Las direcciones son números de palabra*: la dirección siguiente a una instrucción es la dirección actual más su tamaño en palabras.

### Un listado con -T

`-T` pide a `v32as` un *listado* en lugar de un archivo: la codificación de cada instrucción, con su dirección cuando le dices dónde se carga el programa (`-c` para un cartucho):

```sh
v32as -T -c clear.asm | head -n 12
```

```text
OFFSET:      0x20000000
instruction: 0x4E000000
immediate:   0xFF400000
-----------------------
OFFSET:      0x20000002
instruction: 0x60000202
-----------------------
OFFSET:      0x20000003
instruction: 0x62000200
immediate:   0x00000010
-----------------------
```

Toma las dos primeras para ver cómo se construye la palabra de instrucción (la estructura está en la tabla de [formato de instrucción](../asmref.es.md#formato-de-instrucción): bits 31-26 el código de operación, bit 25 "tiene un inmediato", bits 24-21 el registro de destino, bits 20-17 el registro de origen, bits 13-0 el número de puerto para `in` y `out`):

- `0x4E000000` en binario empieza por `010011 1 0000...`: el código de operación `010011` es `mov`, el bit siguiente (1) dice "sigue una palabra de inmediato", y el campo del registro de destino es 0, así que `R0`. El inmediato, `0xFF400000`, es el color.
- `0x60000202` empieza por `011000 0 ...`: el código de operación `011000` es `out`, sin inmediato (el valor viene de un registro, campo del registro de origen 0, `R0`), y los 14 bits bajos, `0x202`, son el número de puerto: **`GPU_ClearColor` es el puerto `0x202`**. La [tabla de puertos de la GPU](../asmref.es.md#gpu) enumera todos los puertos.

El listado también muestra que `out GPU_Command, GPUCommand_ClearScreen` ocupa dos palabras, `0x62000200` (código de operación `out`, indicador de inmediato activo, puerto `0x200`) y el inmediato `0x10`: `out` puede enviar un registro o una constante. Volverás a usar `-T` en el capítulo [15](15-debugging.es.md).

### La definición de ROM, a mano

Un cartucho es más que un programa. También contiene las texturas y los sonidos, y un título. La herramienta que lo junta todo, `packrom`, lee un pequeño archivo XML que enumera las partes. Escríbelo tú mismo (es [examples/hello/clear.romdef](examples/hello/clear.romdef)):

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Clear" version="1.0" />
    <binary path="obj/clear.vbin" />
    <textures />
    <sounds />
</rom-definition>
```

(Le di la extensión `.romdef` para que no se confunda con los archivos `.xml` que `v32as` escribirá para el mismo programa dentro de un momento, ni se borre con ellos. A `packrom` le da igual cómo se llame el archivo).

- **`<rom type="cartridge" ...>`**: qué tipo de ROM es. Un `cartridge` es un juego; el otro tipo, `bios`, es el programa de arranque de la consola. `title` es el nombre guardado en el cartucho (hasta 63 caracteres). `version` es la versión propia del cartucho, `MAJOR.MINOR`.
- **`<binary path="obj/clear.vbin" />`**: el programa. (El archivo está en la carpeta `obj/`, y este XML está junto a `clear.asm`). La ruta es **relativa al archivo XML**, y el archivo debe existir: lo genera el ensamblador.
- **`<textures />`, `<sounds />`**: las listas de texturas y sonidos. Por ahora ambas están vacías. Para cada entrada escribirías `<texture path="ship.vtex" />`: el archivo *convertido*, no el PNG. El orden importa: la primera textura es la número 0.

### Empaquétalo

```sh
mkdir -p bin
packrom -v clear.romdef -o bin/clear.v32
```

```text
loading ROM definition from input file
packing ROM contents into output file
packing successful
```

(`-v` significa "verbose", detallado; sin él, `packrom` no imprime nada). `packrom` no crea la carpeta `bin/`, y por eso está ahí el `mkdir`: **ninguna de las herramientas oficiales crea carpetas**. Ahora ya hay un cartucho:

```sh
ls -l bin
```

```text
-rw-r--r-- 1 root root 172 Nov 28 09:49 clear.v32
```

### El archivo del cartucho

172 bytes: una cabecera de 128 bytes y luego el programa, byte a byte el archivo `.vbin` de 44 bytes. Esta es la cabecera, 32 palabras:

```sh
od -A d -t x4 -w16 -N 128 bin/clear.v32
```

```text
0000000 2d323356 54524143 00000001 00000000
0000016 61656c43 00000072 00000000 00000000
0000032 00000000 00000000 00000000 00000000
*
0000080 00000001 00000000 00000000 00000000
0000096 00000080 0000002c 000000ac 00000000
0000112 000000ac 00000000 00000000 00000000
```

| Desplazamiento (bytes) | Valor | Significado |
|---|---|---|
| 0 | `V32-CART` | firma de un cartucho (`V32-BIOS` para una BIOS) |
| 8, 12 | `1`, `0` | la versión y la revisión de Vircon32 para las que se hizo el cartucho |
| 16 | `Clear` | el título, como texto, 64 bytes, rellenado con ceros (aquí los bytes `43 6c 65 61 72`, mostrados al revés por `od`: `61656c43 00000072`) |
| 80, 84 | `1`, `0` | la versión y la revisión propias del cartucho (`<rom version="1.0">`) |
| 88, 92 | `0`, `0` | número de texturas y número de sonidos |
| 96, 100 | `0x80`, `0x2c` | **dónde está el programa** (byte 128, justo después de la cabecera) y **cuánto ocupa** (44 bytes) |
| 104, 108 | `0xac`, `0` | dónde están las texturas (justo después del programa) y su tamaño: ninguno |
| 112, 116 | `0xac`, `0` | dónde están los sonidos, y su tamaño: ninguno |

La estructura completa es `[header][program][textures...][sounds...]` sin huecos, y se describe en [ROM V32 empaquetada](../asmref.es.md#rom-v32-empaquetada). Eso es todo lo que es un cartucho.

### Ejecútalo

**En el emulador oficial.** Inícialo (el programa se llama `Vircon32`) y usa *Cartridge, Load cartridge...* para abrir `bin/clear.v32` y luego *Console, Power ON*; o pasa el archivo en la línea de comandos y se encenderá solo:

```sh
Vircon32 bin/clear.v32
```

La consola arranca pasando por el logotipo de la BIOS y luego empieza tu cartucho: una pantalla azul oscuro.

**En v32sim, sin ventana.** Si instalaste `v32sim`, puedes ejecutar el cartucho sin ventana y hacer que guarde una captura de pantalla:

```sh
BIOS=/usr/local/Vircon32/Emulator/Bios/StandardBios.v32      # o donde esté la tuya
v32sim -B $BIOS --fast -q -r -x --max-frames=700 --screenshot-at=30 --screenshot-file=shot-%d.png bin/clear.v32 </dev/null
```

```text
[screenshot] frame 30: wrote shot-30.png
```

Qué significan las opciones: `-B` nombra el archivo de la BIOS; `--fast` ejecuta lo más rápido posible en lugar de en tiempo real; `-q` es "silencioso, para scripts"; `-r` ejecuta en lugar de esperar comandos del depurador; `-x` hace que el código de salida indique cómo terminó el programa (2 significa "detenido en el límite de fotogramas", que es lo que pedimos con `--max-frames`); `--screenshot-at=30` toma una imagen tras el fotograma 30 del cartucho; `</dev/null` no le da ninguna entrada. **El fotograma 0 es el primer fotograma del cartucho**, después del logotipo de la BIOS (que lleva unos 250 fotogramas, y `--max-frames` también los cuenta, así que `--max-frames=700` deja margen). La imagen es un PNG normal de 640 x 360: una pantalla de `0xFF400000`.

### Deja que v32as escriba el XML

Ya has escrito un archivo XML una vez, así que sabes lo que contiene. Escribirlo a mano para cada juego, y mantenerlo sincronizado con el ensamblador, sería un fastidio y un lugar fácil para cometer errores (el número de una textura en el programa debe coincidir con su posición en el XML). `v32as` puede escribirlo a partir del código fuente: para eso están las líneas `%title` y `%version` de `clear.asm`.

```sh
v32as --rom-xml obj/clear.xml -o obj/clear.vbin clear.asm
cat obj/clear.xml
```

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Clear" version="1.0" />
    <binary path="clear.vbin" />
    <textures>
    </textures>
    <sounds>
    </sounds>
</rom-definition>
```

Es igual que el tuyo, salvo por los espacios en blanco y la ruta: el XML generado reside en `obj/` junto al `.vbin`, así que la ruta es simplemente `clear.vbin` (las rutas son relativas al XML). El título y la versión salen de las directivas, el binario es el archivo que el ensamblador acaba de escribir, y las listas vacías están vacías porque el fuente no tiene líneas `%texture` ni `%sound`. `packrom obj/clear.xml -o bin/clear.v32` produciría ahora el mismo cartucho.

### Deja que v32as escriba el script de compilación

Un paso más del mismo tipo. `--build-scripts` escribe un script que hace toda la compilación, para que escribas un solo comando cada vez que cambie el código fuente:

```sh
v32as --build-scripts -o obj/clear.vbin clear.asm
ls . obj
```

```text
.:
Make.bat  Make.sh  clear.asm  clear.romdef  obj

obj:
clear.vbin  clear.xml  clearOpt.xml
```

`Make.sh` es un script de shell para Linux y macOS; `Make.bat` es su gemelo para Windows; ambos se escriben junto al fuente. (También está `clearOpt.xml`, la definición de un cartucho gemelo *optimizado*; el capítulo [5](05-build-pipeline.es.md#la-compilación-optimizada-opt) lo explica). Ejecuta el script:

```sh
./Make.sh        # Linux, macOS; en Windows:  Make.bat
```

```text
Optimize the ASM code
--------------------------

Assemble the ASM code
--------------------------

Pack the ROM
--------------------------

BUILD SUCCESSFUL
```

(Si la shell dice "permission denied", usa `bash Make.sh` una vez). El paso "Optimize the ASM code" solo aparece si `v32opt` está instalado; si no, el script dice `note: v32opt not used -- skipping the optimized (Opt) build` y sigue sin él. `Make.sh` crea `bin/` y `obj/` si hace falta, vuelve a ensamblar, vuelve a escribir el XML y empaqueta `bin/clear.v32`. Si un paso falla, el script se detiene en él e imprime `BUILD FAILED`, con el mensaje de la herramienta que falló justo encima. El capítulo [5](05-build-pipeline.es.md#scripts-de-compilación-generados) lee el script línea a línea. Por ahora, recuerda que el script lo regenera `v32as --build-scripts`, así que *un programa por carpeta* evita sorpresas: compilar otro programa con `--build-scripts` en la misma carpeta sustituye `Make.sh` por el del otro programa.

A partir de aquí, los programas se compilan exactamente con esta receta:

```sh
v32as --build-scripts -o obj/NAME.vbin NAME.asm && ./Make.sh
```

y se ejecutan con `bin/NAME.v32`. `rm -rf bin obj Make.sh Make.bat` devuelve la carpeta a solo fuentes y recursos.

## Texto con la fuente de la BIOS

En Vircon32, el texto no es más que dibujo. La BIOS lleva una textura (la número **-1**) que contiene una fuente, una imagen de 10 x 20 píxeles para cada carácter, y las imágenes están numeradas por el código del carácter: la región `65` es `A`, la región `48` es `0`. Para imprimir `Hi`, dibujas la región 72 (`H`) en alguna posición y luego la región 105 (`i`) diez píxeles a la derecha. No hay ninguna instrucción "print". Una **región** es un rectángulo de una textura; el [capítulo 8](08-graphics.es.md#regiones-y-puntos-de-anclaje) trata de ellas.

Este es un programa que imprime dos líneas, una de ellas con un contador. Usa tres archivos de inclusión de [examples/lib/](examples/lib/README.es.md): [hw.inc](examples/lib/hw.inc) (nombres y pequeñas macros) al principio, y [text.asm](examples/lib/text.asm) (rutinas que dibujan cadenas y números) al final. Se explican en los capítulos [6](06-preprocessor-and-macros.es.md#una-biblioteca-de-juego) y [8](08-graphics.es.md#texto); por ahora, simplemente úsalos. Crea `hello.asm`:

```asm
; hello.asm: texto en pantalla con la fuente de la BIOS
%include "../lib/hw.inc"
%title   "Hello, text"
%version 1.0

_main:
_frame:
    CLEAR COLOR_DARKBLUE            ; borra el fotograma anterior

    mov   R1, 150                   ; y de la primera línea
    mov   R2, _greeting
    call  _print_centered           ; centrada en la pantalla de 640 píxeles

    mov   R0, 200                   ; x de la segunda línea
    mov   R1, 200                   ; y
    mov   R2, _frames_label
    call  _print_string             ; devuelve R0 = la x tras el texto
    in    R2, TIM_FrameCounter      ; el número de fotogramas desde que arrancó el cartucho
    call  _print_int                ; lo dibuja en (R0, R1), justo después de la etiqueta

    wait
    jmp   _frame

_greeting:
    string "Hello, Vircon32!"
_frames_label:
    string "frame counter: "

%include "../lib/text.asm"
```

Compílalo y ejecútalo:

```sh
v32as --build-scripts -o obj/hello.vbin hello.asm && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=30 --screenshot-file=shot-%d.png bin/hello.v32 </dev/null
```

![Hello, Vircon32! y un contador de fotogramas](images/hello-text.png)

Lo nuevo:

- **`%include "../lib/hw.inc"`** pega otro archivo en este punto. La ruta es relativa a este archivo. `hw.inc` no contiene código propio, solo nombres (`COLOR_DARKBLUE`, `SCREEN_W`, ...) y *macros*. Una **macro** es un nombre que el ensamblador sustituye por varias líneas; aquí `CLEAR COLOR_DARKBLUE` se convierte en las tres líneas del programa anterior. Puedes ver lo que hace una macro con `-E -P`, que imprime el código fuente tras el preprocesado:

  ```sh
  v32as -E -P hello.asm | grep -v '^ *;' | grep -v '^$' | head -n 5
  ```

  ```text
  _main:
  _frame:
      mov   R0, 0xFF400000
      out   GPU_ClearColor, R0
      out   GPU_Command, GPUCommand_ClearScreen
  ```

  (El capítulo [6](06-preprocessor-and-macros.es.md) trata de cómo escribir las tuyas. Los nombres de las macros se escriben en mayúsculas para que destaquen entre las instrucciones).

- **Dos etiquetas en un mismo lugar.** `_main:` y `_frame:` nombran la misma dirección. `_main` marca "donde empieza el programa", `_frame` "el principio del bucle", y de momento no hace falta ejecutar nada antes del bucle.

- **`call _print_centered`** salta a una rutina y recuerda adónde volver; la rutina termina con `ret`. Una rutina es donde pones el código que necesitan varios sitios. Cómo funcionan `call` y `ret` es el tema del capítulo [4](04-assembly-essentials.es.md#subrutinas-y-la-pila); por ahora, una rutina recibe sus **argumentos en registros**: `_print_string` quiere `R0` = x, `R1` = y, `R2` = la dirección de la cadena, y `_print_int` quiere el número en `R2`. El comentario de cabecera de cada rutina en `text.asm` dice cuáles. (Esta es la *convención de registros* de la serie: los argumentos en `R0`, `R1`, `R2`...; un resultado en `R0`; una rutina conserva todos los registros que no devuelve).

- **`string "Hello, Vircon32!"`** es una *directiva de datos*: pone los caracteres en el programa, **una palabra de 32 bits por carácter**, seguidos de una palabra a cero que marca el final. En esta máquina no hay bytes, así que un carácter ocupa una palabra entera. Una etiqueta delante (`_greeting:`) da nombre a los datos, y `mov R2, _greeting` carga la *dirección* del primer carácter. Los datos van *después* del código: la CPU intentaría ejecutarlos si el programa llegara hasta ellos, y aquí el `jmp _frame` se asegura de que no ocurra.

- **`in R2, TIM_FrameCounter`** es lo contrario de `out`: *lee* un puerto y lo guarda en un registro. `TIM_FrameCounter` es el número de fotogramas desde el encendido, **incluido el logotipo de la BIOS**, y por eso la captura dice 281 en el fotograma 30 del cartucho en lugar de 30.

Este es el corazón de `text.asm`, para que lo de "no hay instrucción print" no sea un misterio. Esto es `_print_string`:

```asm
_print_string:
    push  R2
    push  R3
    mov   R3, -1
    out   GPU_SelectedTexture, R3       ; la textura de la BIOS contiene la fuente
    out   GPU_DrawingPointY, R1
_print_string_loop:
    mov   R3, [R2]                      ; el siguiente carácter
    jf    R3, _print_string_done        ; un 0 termina la cadena
    out   GPU_SelectedRegion, R3        ; fuente de la BIOS: número de región = código del carácter
    out   GPU_DrawingPointX, R0
    out   GPU_Command, GPUCommand_DrawRegion
    iadd  R0, 10                        ; cada carácter mide 10 píxeles de ancho
    iadd  R2, 1                         ; siguiente palabra = siguiente carácter
    jmp   _print_string_loop
_print_string_done:
    pop   R3
    pop   R2
    ret
```

Selecciona la textura de la BIOS; recuerda la y de la línea; luego, para cada carácter: léelo (`mov R3, [R2]`: los corchetes significan "la palabra que está en la dirección contenida en `R2`"); detente en el cero (`jf` es "salta si es falso", es decir, si el registro vale 0); selecciona la región con ese número; fija la x; ordena a la GPU que la dibuje; avanza 10 píxeles a la derecha y a la siguiente palabra. Las parejas `push`/`pop` guardan y restauran los registros que la rutina toma prestados, para que quien la llama no los pierda. Eso es todo el dibujado de texto en esta consola, y el capítulo [8](08-graphics.es.md#texto) se basa en ello.

## Mover un cuadrado con el mando

Un juego lee la entrada, actualiza su estado, dibuja y espera. Este es el más pequeño: un cuadrado que sigue a la cruceta. Crea `square.asm`:

```asm
; square.asm: un cuadrado que mueves con la cruceta del mando 0
%include "../lib/hw.inc"
%title   "Hello, square"
%version 1.0

; variables en RAM (una palabra cada una, desde la dirección 0 hacia arriba)
%define VAR_X       0x00            ; borde izquierdo del cuadrado, en píxeles
%define VAR_Y       0x01            ; borde superior

; constantes
%define SIZE        40              ; el cuadrado mide 40 x 40 píxeles
%define SPEED       4               ; píxeles por fotograma
%define MAX_X       600             ; SCREEN_W - SIZE
%define MAX_Y       320             ; SCREEN_H - SIZE

_main:
    mov   R0, 300                   ; empieza más o menos en el centro
    mov   [VAR_X], R0
    mov   R0, 160
    mov   [VAR_Y], R0

_frame:
    ; ---- actualización ----
    SELECT_PAD 0                    ; ahora los puertos INP_Gamepad* describen el mando 0
    mov   R5, [VAR_X]               ; R5 = x, R6 = y durante el resto del fotograma
    mov   R6, [VAR_Y]

    in    R0, INP_GamepadLeft
    igt   R0, 0                     ; R0 = 1 mientras Left está pulsado, si no 0
    jf    R0, _no_left
    isub  R5, SPEED
_no_left:
    in    R0, INP_GamepadRight
    igt   R0, 0
    jf    R0, _no_right
    iadd  R5, SPEED
_no_right:
    in    R0, INP_GamepadUp
    igt   R0, 0
    jf    R0, _no_up
    isub  R6, SPEED
_no_up:
    in    R0, INP_GamepadDown
    igt   R0, 0
    jf    R0, _no_down
    iadd  R6, SPEED
_no_down:

    imax  R5, 0                     ; mantiene el cuadrado en la pantalla
    imin  R5, MAX_X
    imax  R6, 0
    imin  R6, MAX_Y
    mov   [VAR_X], R5
    mov   [VAR_Y], R6

    ; ---- dibujo ----
    CLEAR COLOR_DARKBLUE
    mov   R0, R5                    ; _fill_rect: R0 = x, R1 = y, R2 = ancho, R3 = alto, R4 = color
    mov   R1, R6
    mov   R2, SIZE
    mov   R3, SIZE
    mov   R4, COLOR_YELLOW
    call  _fill_rect

    wait
    jmp   _frame

%include "../lib/draw.asm"
```

Compílalo y luego ejecútalo en v32sim con un mando controlado por script (Right pulsado del fotograma 10 al 40 y luego Down del 50 al 70):

```sh
v32as --build-scripts -o obj/square.vbin square.asm && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=100 --screenshot-file=shot-%d.png --input='Right@10-40,Down@50-70' bin/square.v32 </dev/null
```

![el cuadrado amarillo tras moverse a la derecha y hacia abajo](images/hello-square.png)

En el emulador oficial, mantén pulsadas las flechas. Lo nuevo:

- **Variables.** La posición del cuadrado debe recordarse de un fotograma a otro, y los registros no bastan (todas las rutinas los usan). Las variables residen en la **RAM**: las primeras palabras de la RAM, `0x00` y `0x01`, a las que el programa da nombre con `%define VAR_X 0x00`. Un `%define NAME value` hace que el ensamblador sustituya `NAME` por el valor allí donde aparezca. `mov [VAR_X], R0` guarda `R0` en la palabra de RAM de la dirección 0; `mov R5, [VAR_X]` la vuelve a cargar. **La RAM se pone a cero al encender**, y la pila está en la parte *alta* de la RAM, así que las direcciones bajas son seguras. Por qué una etiqueta del programa no puede ser la variable (el cartucho es de solo lectura) se explica en el capítulo [4](04-assembly-essentials.es.md#memoria-ram-rom-y-variables).

- **Leer el mando.** Los cuatro mandos comparten un mismo conjunto de puertos, así que primero *seleccionas* uno (`SELECT_PAD 0` escribe el puerto `INP_SelectedGamepad`) y luego lees los puertos `INP_GamepadLeft`, `INP_GamepadUp`, etc. Una lectura no devuelve 0 o 1, sino un *número de fotogramas* con signo: positivo mientras el botón está pulsado (1 en el primer fotograma), cero o negativo mientras está suelto. Así que "¿está pulsado Left?" es "¿es el número mayor que cero?", que es `igt R0, 0` (mayor que entero: sustituye `R0` por 1 si `R0 > 0`, si no por 0). El [capítulo 9](09-input.es.md#qué-devuelve-una-lectura) explica estos números.

- **Decidir.** `jf R0, _no_left` es "salta a `_no_left` si `R0` es falso (cero)": se salta la instrucción siguiente cuando Left no está pulsado. Si no, `isub R5, SPEED` resta, como enteros, 4 a x. Un `if` de dos líneas.

- **Limitar.** `imax R5, 0` hace que `R5` valga al menos 0; `imin R5, MAX_X` hace que valga como mucho 600. Juntos mantienen el cuadrado dentro de la pantalla. (`MAX_X` se escribe como 600: el ensamblador no tiene aritmética de constantes en los operandos, así que ahí no se puede escribir `SCREEN_W - SIZE`. El capítulo [6](06-preprocessor-and-macros.es.md#definiciones-y-expresiones) muestra cómo hacer que lo calcule el preprocesador).

- **Un rectángulo relleno** lo dibuja `_fill_rect` de [draw.asm](examples/lib/draw.asm), que recibe x, y, ancho, alto y color en `R0` a `R4`. (Cómo lo hace con una región de un píxel de la textura de la BIOS, estirada, se explica en el capítulo [8](08-graphics.es.md#rectángulos)).

- **El orden del fotograma**: leer la entrada, actualizar, `CLEAR`, dibujar, `wait`. La pantalla debe borrarse en cada fotograma, porque la GPU dibuja encima de lo que ya hay.

El 4 de `SPEED` son píxeles por fotograma, así que el cuadrado cruza el ancho de la pantalla en 2.5 segundos. Las cifras de la captura salen exactamente como dice el programa: 31 fotogramas de Right a 4 píxeles desde x = 300 ponen el borde izquierdo en 424, y 21 fotogramas de Down desde y = 160 ponen el borde superior en 244. Ese es el tipo de comprobación que `v32sim` facilita.

## Añadir una textura

Los juegos de verdad dibujan imágenes. En Vircon32 una imagen es una **textura**: un archivo PNG que se convierte al formato `.vtex` de la consola y se guarda en el cartucho. Luego defines **regiones** (rectángulos) de ella y las dibujas.

### Crea una imagen

Necesitas un PNG. La carpeta de ejemplo tiene un generador, así que no tienes que dibujar uno: [examples/hello/make_assets.py](examples/hello/make_assets.py) escribe la hoja de sprites, una imagen de 64 x 32 con una pequeña nave y la misma nave con la llama del motor encendida, una al lado de la otra, en `assets/ship.png`. Solo usa la biblioteca estándar de Python 3 (el PNG se escribe con `zlib` y `struct`). El PNG generado también está incluido en el repositorio, así que este paso es opcional.

```sh
python3 make_assets.py
```

```text
wrote assets/ship.png (64 x 32)
```

Usa el PNG que quieras en su lugar; las reglas son que mida como máximo 1024 x 1024 píxeles, y que la transparencia del PNG se convierte en transparencia en pantalla.

### El programa

`sprite.asm` es `square.asm` con un sprite en lugar de un rectángulo. Estas son las partes que cambian:

```asm
%title   "Hello, sprite"
%version 1.0
%texture TEX_SHIP "assets/ship.png"     ; TEX_SHIP pasa a ser la textura número 0

; regiones de TEX_SHIP
%define REGION_PLAIN    0           ; la nave
%define REGION_FLAME    1           ; la nave con el motor encendido

_main:
    ; define las dos regiones una vez; quedan definidas durante toda la ejecución
    SELECT_TEXTURE TEX_SHIP
    DEFINE_REGION REGION_PLAIN, 0,  0, 31, 31, 16, 16   ; mitad izquierda de la imagen
    DEFINE_REGION REGION_FLAME, 32, 0, 63, 31, 16, 16   ; mitad derecha
    ...

    ; (la parte de actualización no cambia, pero los límites son ahora MIN_X 16 ... MAX_X 624, MIN_Y 16 ... MAX_Y 344)

    ; el motor arde mientras Up está pulsado: "pulsado" es 1 o 0, que es el número de región
    in    R7, INP_GamepadUp
    igt   R7, 0                     ; R7 = 0 (REGION_PLAIN) o 1 (REGION_FLAME)

    ; ---- dibujo ----
    CLEAR COLOR_DARKBLUE
    SELECT_TEXTURE TEX_SHIP         ; (CLEAR no la cambia; se deja por claridad)
    out   GPU_SelectedRegion, R7
    DRAW  R5, R6
```

El programa completo está en [examples/hello/sprite.asm](examples/hello/sprite.asm). Compílalo y ejecútalo, volando a la derecha y luego hacia arriba:

```sh
v32as --build-scripts -o obj/sprite.vbin sprite.asm && ./Make.sh
v32sim -B $BIOS --fast -q -r -x --max-frames=400 --screenshot-at=60 --screenshot-file=shot-%d.png --input='Right@10-30,Up@40-70' bin/sprite.v32 </dev/null
```

![la nave, con el motor encendido](images/hello-sprite.png)

Tres cosas nuevas:

**La directiva `%texture`.** `%texture TEX_SHIP "assets/ship.png"` le dice a `v32as` "este cartucho tiene una textura, llamada `TEX_SHIP`, hecha a partir de este PNG". Tres consecuencias:

1. El ensamblador añade la textura al XML que escribe (más abajo).
2. `TEX_SHIP` se convierte en una **constante que contiene el número de la textura**. Las texturas se numeran 0, 1, 2, ... en el orden de sus directivas, así que `TEX_SHIP` es 0. Nunca escribes el número; usas el nombre, de modo que el programa y el cartucho siempre coinciden.
3. El script de compilación aprende que `assets/ship.png` debe convertirse con `png2vircon`.

**Definir una región.** Una textura es una imagen grande, y un cartucho puede contener cientos de sprites en ella, así que antes de dibujar describes qué rectángulo quieres. `DEFINE_REGION id, minx, miny, maxx, maxy, hotx, hoty` (una macro de `hw.inc`) escribe los siete puertos de la GPU que lo hacen, para la textura *seleccionada*. Puedes verlos con `-E -P`:

```text
    mov   R0, 0
    out   GPU_SelectedTexture, R0
    mov   R0, 0
    out   GPU_SelectedRegion, R0
    mov   R0, 0
    out   GPU_RegionMinX, R0
    ...
    mov   R0, 16
    out   GPU_RegionHotspotY, R0
```

La región 0 es el rectángulo de (0, 0) a (31, 31) de la textura, en píxeles de *textura*, **inclusivo** (de 0 a 31 son 32 píxeles). La región 1 es la mitad derecha. El **punto de anclaje** (hotspot), (16, 16), es el punto de la región que se coloca en la posición de dibujo: el centro del sprite, así que `DRAW R5, R6` pone el centro de la nave en (x, y) y los límites (de 16 a 624) mantienen el sprite entero en pantalla. Las regiones no tienen contenido cuando arranca el cartucho, así que *define siempre una región antes de dibujarla*; quedan definidas hasta que las cambies. El [capítulo 8](08-graphics.es.md#regiones-y-puntos-de-anclaje) trata las regiones y los puntos de anclaje, y la visión desde la GPU está en [Texturas y regiones de la GPU](../asmref.es.md#texturas-y-regiones-de-la-gpu).

**Un truco que vale la pena observar.** `igt R7, 0` deja 0 o 1 en `R7`, que son exactamente los números de las dos regiones, así que `out GPU_SelectedRegion, R7` elige la nave normal o la de la llama, según esté pulsado Up o no. No hay ningún `if`. Darse cuenta de que una comparación ya produce el número que quieres es típico de la programación en ensamblador.

### Los archivos que genera

```sh
v32as --build-scripts -o obj/sprite.vbin sprite.asm
cat obj/sprite.xml
```

```xml
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="Hello, sprite" version="1.0" />
    <binary path="sprite.vbin" />
    <textures>
        <texture path="ship.vtex" />
    </textures>
    <sounds>
    </sounds>
</rom-definition>
```

Fíjate en la ruta: **`ship.vtex`**, no `assets/ship.png`. El XML nombra el archivo *convertido*, sin la carpeta, y `packrom` lo busca **junto al XML**. El script tiene un paso nuevo, entre el ensamblado y el empaquetado, que lo genera (en `obj/`, junto al XML):

```sh
"$PNG2VIRCON" assets/ship.png -o obj/ship.vtex || abort_build
```

(`png2vircon` lee el PNG y escribe el `.vtex`: una pequeña cabecera y luego una palabra de color de 32 bits por píxel). Ejecuta `./Make.sh` y la cadena produce `bin/sprite.v32`. El [capítulo 5](05-build-pipeline.es.md#la-definición-de-rom-xml) contiene todas las reglas de las rutas.

## Siguientes pasos

Has recorrido el ciclo completo: escribir ensamblador con directivas, ensamblar, convertir los recursos, escribir la definición, empaquetar y ejecutar, primero a mano y luego con el script de compilación.

- ¿Quieres el lenguaje en pocas palabras: registros, memoria, saltos, rutinas? El capítulo [4](04-assembly-essentials.es.md).
- ¿Quieres entender cada directiva, el XML y el script de compilación? El capítulo [5](05-build-pipeline.es.md).
- ¿Quieres empezar a hacer un juego? Los capítulos [7](07-game-loop-and-timing.es.md) a [10](10-sound.es.md) enseñan las piezas, y el [11](11-tutorial-pong.es.md) las junta.

---

← [2. Instalación](02-installing.es.md) · [Índice](README.es.md) · [4. Lo esencial del ensamblador](04-assembly-essentials.es.md) →
