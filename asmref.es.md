[English](asmref.md) | **Español** | [Français](asmref.fr.md)

# v32ref: referencia del lenguaje ensamblador de Vircon32

Una guía de referencia rápida, densa en información y en formato markdown, sobre los detalles
del sistema Vircon32 y los mnemónicos de su lenguaje ensamblador, pensada como ayuda para el
desarrollo.

La información de este documento se basa en los documentos oficiales de especificación de
Vircon32 y en el código fuente de Vircon32, y se ha contrastado con el código fuente de
DesktopEmulator y DevelopmentTools oficiales (`ComputerSoftware`) y con
ExtendedDevTools/v32tools ([v32as], [v32cc], [v32sim], [v32opt], [v32cxx]; consulta
[Cadena de herramientas](#cadena-de-herramientas)). La mayoría de las imágenes provienen de los documentos de
especificación.

Este documento se basa en Vircon32 DevTools **v26.11.05** o posterior; las versiones
anteriores presentarán incoherencias.

Convenciones usadas en todo el documento:

  * Vircon32 es una máquina **de 32 bits direccionada por palabras**: no hay bytes.
    Toda dirección, puntero, desplazamiento, tamaño y cantidad de este documento se expresa en
    **palabras de 32 bits** salvo que se diga lo contrario (los desplazamientos de *archivo*
    de cartucho/VTEX/VSND en la cabecera de la ROM son la excepción: esos están en
    bytes).

  * Los enteros son de 32 bits en complemento a dos; los flotantes son IEEE-754 de precisión
    simple. Un registro contiene cualquiera de los dos, como patrón de bits: solo la
    instrucción que elijas determina cómo se interpreta.

  * `DSTREG` es el registro de la primera posición de operando (y, en la mayoría de las
    instrucciones, también el destino); `SRCREG` es el registro de la
    segunda posición; `Immediate` es una constante que sigue a la palabra de la
    instrucción.

Esta referencia forma parte de **v32ref**: la [presentación general](README.es.md) enumera las
series de tutoriales construidas sobre ella ([v32as](v32as/README.es.md), [v32lua](v32lua/README.es.md), ...).

[v32lua]: https://github.com/wedge1020/v32lua
[v32as]: https://github.com/wedge1020/v32as
[v32cc]: https://github.com/wedge1020/v32cc
[v32sim]: https://github.com/wedge1020/v32sim
[v32opt]: https://github.com/wedge1020/v32opt
[v32cxx]: https://github.com/wedge1020/v32cxx

## contenido

  * [Recursos en Internet](#recursos-en-internet)
  * [Cadena de herramientas](#cadena-de-herramientas)
  * [Referencia rápida del sistema](#referencia-rápida-del-sistema)
  * [Sintaxis del lenguaje ensamblador](#sintaxis-del-lenguaje-ensamblador)
  * [Directivas de datos del ensamblador](#directivas-de-datos-del-ensamblador)
  * [Un programa mínimo](#un-programa-mínimo)
  * [Códigos de error de la CPU](#códigos-de-error-de-la-cpu)
  * [Conjunto de instrucciones de Vircon32: vista por categorías](#conjunto-de-instrucciones-de-vircon32-vista-por-categorías)
  * [Conjunto de instrucciones de Vircon32: vista detallada](#conjunto-de-instrucciones-de-vircon32-vista-detallada)
  * [Registros de Vircon32](#registros-de-vircon32)
    * [Registros de propósito general](#registros-de-propósito-general)
    * [Registros internos](#registros-internos)
    * [Operaciones de pila](#operaciones-de-pila)
    * [Operaciones de cadena](#operaciones-de-cadena)
    * [Convención de llamada](#convención-de-llamada)
  * [Indicadores de control](#indicadores-de-control)
  * [Señales de control](#señales-de-control)
    * [Cómo se ejecuta un fotograma](#cómo-se-ejecuta-un-fotograma)
  * [Mapa de memoria de Vircon32](#mapa-de-memoria-de-vircon32)
  * [IOPorts](#ioports)
    * [Distribución de los IOPorts de Vircon32](#distribución-de-los-ioports-de-vircon32)
    * [TIME](#time)
    * [RNG](#rng)
    * [GPU](#gpu)
      * [Comandos de la GPU](#comandos-de-la-gpu)
      * [Comandos del puerto de mezcla activa de la GPU](#comandos-del-puerto-de-mezcla-activa-de-la-gpu)
    * [SPU](#spu)
      * [Comandos de la SPU](#comandos-de-la-spu)
      * [Estados de los canales de la SPU](#estados-de-los-canales-de-la-spu)
    * [INPUT](#input)
    * [CARTRIDGE](#cartridge)
    * [MEMCARD](#memcard)
  * [Instrucciones de Vircon32](#instrucciones-de-vircon32)
  * [BIOS de Vircon32](#bios-de-vircon32)
    * [Textura de la BIOS de Vircon32](#textura-de-la-bios)
    * [Fuente de la BIOS de Vircon32](#fuente-de-la-bios)
  * [Especificaciones binarias de Vircon32](#especificaciones-binarias-de-vircon32)
    * [Formato de instrucción](#formato-de-instrucción)
    * [ROM V32 empaquetada](#rom-v32-empaquetada)
    * [VBIN ensamblado](#vbin-ensamblado)
    * [Textura VTEX](#textura-vtex)
    * [Sonido VSND](#sonido-vsnd)
    * [Archivo de tarjeta de memoria](#archivo-de-tarjeta-de-memoria)
  * [Trampas y detalles del hardware](#trampas-y-detalles-del-hardware)

## Recursos en Internet

  * [Página principal de Vircon32](https://www.vircon32.com/)
  * [Versiones publicadas de Vircon32](https://github.com/vircon32/ComputerSoftware/releases)
  * [Especificaciones de Vircon32](https://github.com/vircon32/Vircon32Documents/tree/main/Specification/English/PDF%20documents):
    * [Parte 1: el sistema Vircon32](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%201%20-%20The%20Vircon32%20System.pdf)
    * [Parte 2: arquitectura de la consola](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%202%20-%20Console%20architecture.pdf)
    * [Parte 3: el procesador (CPU)](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%203%20-%20The%20processor%20\(CPU\).pdf)
    * [Parte 4: el chip gráfico (GPU)](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%204%20-%20The%20graphics%20chip%20\(GPU\).pdf)
    * [Parte 5: el chip de sonido (SPU)](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%205%20-%20The%20sound%20chip%20\(SPU\).pdf)
    * [Parte 6: chips controladores](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%206%20-%20Controller%20chips.pdf)
    * [Parte 7: otros componentes de la consola](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%207%20-%20Other%20console%20components.pdf)
    * [Parte 8: elementos externos](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%208%20-%20External%20elements.pdf)
    * [Parte 9: formatos de archivo](https://github.com/vircon32/Vircon32Documents/blob/main/Specification/English/PDF%20documents/Spec%20part%209%20-%20File%20formats.pdf)
  * [Guías de Vircon32](https://github.com/vircon32/Vircon32Documents/tree/main/Guides/English/PDF%20documents):
    * [Compilador de C](https://github.com/vircon32/Vircon32Documents/blob/main/Guides/English/PDF%20documents/Guide%20-%20Guide%20for%20the%20C%20compiler.pdf)
    * [Funcionamiento de la consola](https://github.com/vircon32/Vircon32Documents/blob/main/Guides/English/PDF%20documents/Guide%20-%20How%20the%20console%20works.pdf)
    * [Crear juegos](https://github.com/vircon32/Vircon32Documents/blob/main/Guides/English/PDF%20documents/Guide%20-%20How%20to%20make%20games.pdf)
    * [Aprender C](https://github.com/vircon32/Vircon32Documents/blob/main/Guides/English/PDF%20documents/Guide%20-%20Learning%20C%20language.pdf)
    * [Ensamblador](https://github.com/vircon32/Vircon32Documents/blob/main/Guides/English/PDF%20documents/Guide%20-%20Programming%20in%20assembly.pdf)
  * [Vircon32 en github](https://github.com/vircon32):
    * [ComputerSoftware.git](https://github.com/vircon32/ComputerSoftware)
    * [ConsoleSoftware.git](https://github.com/vircon32/ConsoleSoftware)
    * [CommunityContent.git](https://github.com/vircon32/CommunityContent)

## Cadena de herramientas

| Herramienta | Propósito                                                                       |
| ----------- | ------------------------------------------------------------------------------- |
| `assemble`  | ensamblador oficial: de `.asm` a `.vbin`                                        |
| `compile`   | compilador de C oficial: de `.c` a `.asm`                                       |
| `packrom`   | empaquetador oficial: `.vbin` + texturas + sonidos a un cartucho `.v32`         |
| [v32as]     | ensamblador (versión en C, sustituto directo de `assemble`, más macros y extensiones) |
| `v32asld`   | enlazador para los objetos reubicables de `v32as -C` (se distribuye con v32as)  |
| [v32cc]     | compilador de C (dialecto oficial e ISO C, compilación separada, libc)          |
| [v32opt]    | optimizador de mirilla (peephole) para ensamblador generado                     |
| [v32sim]    | depurador/simulador en modo texto (puntos de ruptura, puntos de vigilancia, capturas) |
| [v32lua]    | compilador de Lua: de `.lua` (o cartucho de PICO-8 / TIC-80) a `.asm` + XML del cartucho |
| [v32cxx]    | transpilador de C++ a C utilizable con los compiladores de C de Vircon32        |

El flujo habitual es `compile` (o ensamblador escrito a mano) a `.asm`,
`assemble` a `.vbin` y luego `packrom` a un cartucho `.v32` (consulta [ROM V32
empaquetada](#rom-v32-empaquetada)). `v32as -g` escribe un archivo `.debug` (dirección,
archivo, línea, etiqueta) que [v32sim] carga para mostrar el código fuente.

## Referencia rápida del sistema

| Atributo                    | Valor                             |
| --------------------------- | --------------------------------- |
| VirconVersion               | 1                                 |
| VirconRevision              | 0                                 |
| FramesPerSecond             | 60                                |
| CyclesPerSecond             | 15,000,000                        |
| CyclesPerFrame              | CyclesPerSecond / FramesPerSecond |
| ScreenWidth                 | 640                               |
| ScreenHeight                | 360                               |
| GPUTextureSize              | 1024x1024                         |
| GPUMaximumCartridgeTextures | 256                               |
| GPURegionsPerTexture        | 4096                              |
| GPUPixelCapacityPerFrame    | 9 * ScreenPixels                  |
| GPUClearScreenPenalty       | -0.50f                            |
| GPUScalingPenalty           | +0.15f                            |
| GPURotationPenalty          | +0.25f                            |
| SPUMaximumCartridgeSounds   | 1024                              |
| SPUMaximumCartridgeSamples  | 1024 * 1024 * 256                 |
| SPUMaximumBiosSamples       | 1024 * 1024 * 1                   |
| SPUSoundChannels            | 16                                |
| SPUSamplingRate             | 44,100                            |
| SPUSamplesPerFrame          | SPUSamplingRate / FramesPerSecond |
| MaximumCartridgeProgramROM  | 1024 * 1024 * 128                 |
| MaximumBiosProgramROM       | 1024 * 1024 * 1                   |
| RAMSize                     | 1024 * 1024 * 4                   |
| MemoryCardSize              | 1024 * 256                        |
| MemoryBusSlaves             | 4                                 |
| ControlBusSlaves            | 8                                 |
| GamepadPorts                | 4                                 |

NOTA: `RAMSize`, `MemoryCardSize` y los valores de `MaximumProgramROM` están
en **palabras** (RAM: 4M palabras = 16MB; tarjeta de memoria: 256k palabras = 1MB;
ROM del cartucho: 128M palabras = 512MB). `CyclesPerFrame` vale 250,000 y
`SPUSamplesPerFrame` vale 735.

NOTA: los tres valores de "penalización" de la GPU no son un tamaño de pantalla: consulta
[presupuesto de
píxeles de la GPU](#presupuesto-de-píxeles-de-la-gpu) para ver cómo se aplican.

## Sintaxis del lenguaje ensamblador

Un archivo fuente es una secuencia de líneas; cada línea contiene una etiqueta opcional,
una instrucción o directiva de datos opcional y un comentario opcional.

```
; un comentario va desde ';' hasta el final de la línea
_label:                         ; las etiquetas empiezan por '_' y terminan en ':'
    mov   R0, 0x10              ; MNEMÓNICO  operando, operando
    out   GPU_Command, GPUCommand_ClearScreen
```

  * **Las etiquetas** empiezan por un guion bajo (`_start`, `_draw_loop`), distinguen
    mayúsculas de minúsculas y representan una *dirección de palabra*. Se pueden usar
    antes de definirse. Una etiqueta puede compartir línea con la sentencia
    que la sigue.

  * **Los mnemónicos**, **los nombres de registros**, los nombres de IOPort, las constantes y
    `true`/`false` no distinguen mayúsculas de minúsculas (`mov R0, R1`). Las cabeceras oficiales
    usan mnemónicos en minúsculas y registros en mayúsculas. Los nombres de IOPort y las
    constantes (`GPU_Command`, `GPUCommand_ClearScreen`, ...) se enumeran
    en la sección [IOPorts](#ioports).

  * **Registros**: `R0`-`R15`; `R11`-`R15` también se pueden escribir `CR`,
    `SR`, `DR`, `BP`, `SP`. `IP`, `IR`, `IV` *no* son registros de la CPU (consulta
    [Registros internos](#registros-internos)).

  * **Números**: decimales (`42`, `-7`), hexadecimales (`0x2A`) y de coma
    flotante (`3.14`, `-0.25`). Un entero debe caber en 32 bits (`0xFFFFFFFF`
    es -1). También funcionan los literales de carácter (`'A'`, un entero) y `true`/`false`
    (1/0). [v32as] añade los operandos `0b1010`, `2Ah`, `#42` y `label +/-
    integer`, salvo que se ejecute con `--standard`.

  * **Los ceros a la izquierda son una trampa**: el ensamblador oficial lee `0100` como
    el número *decimal* 100, mientras que [v32as] (sin `--standard`) lo lee
    *en octal*. No escribas ceros a la izquierda.

  * **Las cadenas** se escriben entre comillas dobles con los escapes `\n`, `\r`,
    `\t`, `\\`, `\'`, `\"` y `\xHH` (un escape desconocido produce un aviso).

  * **Preprocesador** (oficial): `%define   NAME  tokens`, `%undef`,
    `%ifdef`, `%ifndef`, `%else`, `%endif`, `%include  "file"`, `%error
    "msg"`, `%warning "msg"` (los nombres de directiva van en minúsculas). [v32as]
    añade macros de tipo función, `%if`/`%elif`, `%assign`, `%macro`/`%rep`,
    etiquetas `.local` y más (consulta su README). `%define` es la forma en que el código
    compilado da nombre a las variables en RAM (`%define global_x 0x00000010`): un `%define`
    puede representar cualquier constante, no solo un número.

  * No hay direccionamiento relativo para los saltos: `JMP`/`CALL`/`JT`/`JF`
    reciben una dirección absoluta (etiqueta, número o registro).

### Tamaño de las instrucciones y formas de los operandos

Una instrucción ocupa **1 palabra**, o **2 palabras** cuando tiene
un *Immediate* (la segunda palabra es la constante, consulta [Formato de
instrucción](#formato-de-instrucción)). Una etiqueta usada como operando es un
inmediato.

| Mnemónicos                                                   | Formas de los operandos                    |
| ------------------------------------------------------------ | ------------------------------------------ |
| `HLT` `WAIT` `RET` `MOVS` `SETS`                             | ninguna                                    |
| `PUSH` `POP` `CMPS` `CIF` `CFI` `CIB` `CFB` `NOT` `BNOT`     | `reg`                                      |
| `ISGN` `IABS` `FSGN` `FABS` `FLR` `CEIL` `ROUND` `SIN`       | `reg`                                      |
| `ACOS` `LOG`                                                 | `reg`                                      |
| `IEQ`..`ILE` `AND` `OR` `XOR` `SHL` `IADD`..`IMOD` `IMIN` `IMAX` | `reg, reg` o `reg, integer`            |
| `FEQ`..`FLE` `FADD`..`FMOD` `FMIN` `FMAX`                    | `reg, reg` o `reg, number`                 |
| `ATAN2` `POW`                                                | `reg, reg` (**sin forma con inmediato**)   |
| `JMP` `CALL`                                                 | `reg` o `address`                          |
| `JT` `JF`                                                    | `reg, reg` o `reg, address`                |
| `LEA`                                                        | `reg, [reg]` o `reg, [reg+integer]`        |
| `IN`                                                         | `reg, port`                                |
| `OUT`                                                        | `port, reg` o `port, number`               |
| `MOV`                                                        | las 8 formas de [MOV](#mov)                |

Cosas que la tabla implica y que es fácil olvidar:

  * `PUSH` solo acepta un registro: para apilar una constante, primero muévela con `MOV` a un
    registro.

  * `MOV` no puede guardar un inmediato en memoria, no puede copiar de memoria
    a memoria (usa [MOVS](#movs)) y no puede recibir una etiqueta en sus
    formas `[reg+offset]`: el desplazamiento es un entero sin más. Usa `MOV R1,
    _label` y luego `[R1+n]`.

  * `LEA` solo acepta `[reg]` / `[reg+integer]`: para obtener la dirección de una etiqueta,
    `use MOV Rn, _label`.

  * `ATAN2` y `POW` necesitan ambos valores en registros.

  * `[R+0]` y `[R]` son la misma instrucción (el ensamblador codifica
    `[R+0]` como `[R]`).

  * **Inmediatos flotantes**: en las instrucciones de coma flotante (`FEQ`..`FLE`,
    `FADD`..`FMOD`, `FMIN`, `FMAX`) un número dado como inmediato lo
    convierte el ensamblador en un patrón de bits de flotante: `FADD R0, 1` suma
    `1.0`. Las instrucciones *enteras* rechazan un literal flotante. `MOV R0,
    1.5` y `OUT GPU_DrawingScaleX, 2.0` guardan el patrón de bits del
    flotante. Recuerda que un literal hexadecimal siempre es un patrón de bits en bruto, nunca
    se convierte.

### Registros internos en v32as (extensión)

[v32as] permite que `MOV` lea y escriba `IP`, `IR`, `IV` expandiéndose a una
única instrucción real: `MOV Rn, IP` (dirección de la siguiente instrucción), `MOV
IP, Rn` (un salto), `MOV Rn, IR`, y `MOV IR, Rn` / `MOV IV, Rn` (modifican
la palabra de la siguiente instrucción / su inmediato: solo funciona en código que se ejecuta desde
la RAM). El ensamblador oficial no los acepta.

## Directivas de datos del ensamblador

| palabra clave | forma                          | palabras emitidas                               |
| ------------- | ------------------------------ | ----------------------------------------------- |
| integer       | `integer 1, -2, 0x10`          | una palabra por valor                           |
| float         | `float 1.5, -0.25, 3`          | una palabra por valor (`3` pasa a ser `3.0`)    |
| string        | `string "text\n"`              | una palabra **por carácter** y luego una palabra `0` |
| pointer       | `pointer _a, _b`               | una palabra por etiqueta: su dirección          |
| datafile      | `datafile "path/to/file.bin"`  | el contenido del archivo como palabras little-endian |

Usa comas para separar valores (y crear un "array" de valores).

Extras de [v32as] (no presentes en el ensamblador oficial): `zstring "text"` empaqueta
cuatro caracteres por palabra (el primer carácter en el byte bajo, terminada en
cero, la última palabra rellenada con ceros), y `global _name` / `extern _name` para
enlazar objetos de `v32as -C`, y `%tilemap _name "level.tmx" "Layer"` incluye una
capa de un mapa de Tiled como una etiqueta y una palabra por tile, fila a fila,
con las constantes `_name_WIDTH`, `_name_HEIGHT`, `_name_TILE_WIDTH` y
`_name_TILE_HEIGHT` (necesita v32as 20261224-dev o posterior).
También admite un `.vmap`, `%tilemap _name "layer.vmap" WIDTH [HEIGHT]`, que
solo define las dos primeras (necesita v32as 20261229-dev o posterior).

Lo que debes saber:

  * Un `string` **no** es una cadena de bytes de C: cada carácter ocupa una palabra
    entera (por eso las cadenas de C son `int*` en las cabeceras de Vircon32).

  * El tamaño de un `datafile` debe ser múltiplo de 4 bytes.

  * No hay directivas `org`, de alineación ni de "reservar espacio".
    Las directivas emiten datos **en la ROM del programa**, así que los datos etiquetados son
    de solo lectura (escribir en una dirección de CART provoca `InvalidMemoryWrite`).
    Las variables modificables deben residir en la RAM (`0x00000000`-`0x003FFFFF`)
    en direcciones que asignas tú mismo, normalmente con `%define`;
    inicialízalas al arrancar, copiando los valores iniciales desde la ROM con
    [MOVS](#movs). La pila crece hacia abajo desde la parte alta de la RAM, así que pon
    las variables cerca de la parte baja.

  * El código y los datos comparten un mismo flujo: la primera palabra del programa es el
    punto de entrada (la ejecución empieza en `0x20000000`), así que pon primero tu código de
    arranque y nunca dejes que la ejecución entre en los datos.

## Un programa mínimo

Borra la pantalla a azul oscuro e imprime una línea de texto con la fuente de la
BIOS, una vez por fotograma:

```
; hello.asm
_start:
    out   GPU_SelectedTexture, -1       ; la textura -1 es la textura de la BIOS (fuente)
    out   GPU_ClearColor, 0xFF400000    ; los colores son 0xAABBGGRR: opaco, azul 0x40

_frame:
    out   GPU_Command, GPUCommand_ClearScreen
    mov   R1, _text                     ; R1 = dirección del siguiente carácter
    mov   R2, 100                       ; R2 = x del siguiente carácter
    mov   R3, 100                       ; R3 = y

_next_char:
    mov   R0, [R1]                      ; una palabra por carácter
    jf    R0, _done                     ; el terminador 0 acaba la cadena
    out   GPU_SelectedRegion, R0        ; fuente de la BIOS: número de región = código del carácter
    out   GPU_DrawingPointX, R2
    out   GPU_DrawingPointY, R3
    out   GPU_Command, GPUCommand_DrawRegion
    iadd  R1, 1
    iadd  R2, 10                        ; cada carácter de la BIOS mide 10 píxeles de ancho
    jmp   _next_char

_done:
    wait                                ; espera hasta que empiece el siguiente fotograma
    jmp   _frame

_text:
    string "HELLO VIRCON32"
```

Compilación: `assemble  hello.asm` (o `v32as hello.asm`) escribe `hello.vbin`;
empaquétalo con `packrom` (un cartucho sin texturas ni sonidos solo tiene el
programa, pero su definición de ROM debe seguir conteniendo los elementos `<textures>` y
`<sounds>`, vacíos) y ejecuta el archivo `.v32` en un emulador o en [v32sim].

## Códigos de error de la CPU

Errores en tiempo de ejecución que genera Vircon32:

| Valor | Tipo                 | Descripción                                        |
| ----- | -------------------- | -------------------------------------------------- |
| `0`   | `InvalidMemoryRead`  | lectura de una posición de memoria no válida       |
| `1`   | `InvalidMemoryWrite` | escritura en una posición de memoria no válida     |
| `2`   | `InvalidPortRead`    | lectura no válida de un puerto de solo escritura   |
| `3`   | `InvalidPortWrite`   | escritura no válida en un puerto de solo lectura   |
| `4`   | `StackOverflow`      | apilar superaría el límite inferior de la memoria  |
| `5`   | `StackUnderflow`     | desapilar superaría el límite superior de la memoria |
| `6`   | `DivisionError`      | división por cero                                  |
| `7`   | `ArcCosineError`     | valor indefinido                                   |
| `8`   | `ArcTangent2Error`   | valor indefinido                                   |
| `9`   | `LogarithmError`     | valor indefinido                                   |
| `10`  | `PowerError`         | valor indefinido                                   |

¿Cuándo se produce cada uno?

| Error                | Se produce cuando                                                    |
| -------------------- | -------------------------------------------------------------------- |
| `InvalidMemoryRead`  | se lee fuera de las cuatro páginas, o más allá del final de una página |
| `InvalidMemoryWrite` | se escribe fuera de las páginas, o en BIOS o CART (ambas de solo lectura) |
| `InvalidPortRead`    | `IN` desde un puerto de solo escritura (`GPU_Command`, `SPU_Command`, ...) |
| `InvalidPortWrite`   | `OUT` a un puerto de solo lectura (`GPU_RemainingPixels`, `INP_*`, ...) |
| `StackOverflow`      | `PUSH`/`CALL` que decrementaría `SP` por debajo de 0 (inicio de la RAM) |
| `StackUnderflow`     | `POP`/`RET` tras el cual `SP` queda más allá del final de la RAM     |
| `DivisionError`      | `IDIV`, `IMOD`, `FDIV` o `FMOD` con un divisor igual a cero          |
| `ArcCosineError`     | `ACOS` de un valor fuera del intervalo de -1.0 a 1.0                 |
| `ArcTangent2Error`   | `ATAN2` con ambos operandos a cero                                   |
| `LogarithmError`     | `LOG` de cero o de un valor negativo                                 |
| `PowerError`         | `POW` de una base negativa con un exponente no entero                |

Ten en cuenta que **la división flotante por cero es un error, no infinito**: nada
en el sistema produce un infinito o un NaN mediante la aritmética. Protege
los divisores.

### Qué hace la CPU ante un error

El error no es una excepción que puedas capturar: la CPU guarda el estado de la máquina
en registros, reinicia la pila y salta al gestor de errores de la BIOS,
que muestra el fallo en pantalla y se detiene.

| Registro | Recibe                                                                     |
| -------- | -------------------------------------------------------------------------- |
| `R0`     | código de error (el `Value` de arriba)                                     |
| `R1`     | dirección de la instrucción *posterior* a la que falló (incluida su palabra de inmediato) |
| `R2`     | la palabra de la instrucción que falló (`InstructionRegister`)             |
| `R3`     | el inmediato de la instrucción que falló (`ImmediateValue`)                |
| `SP`/`BP`| reiniciados a `0x003FFFFF`                                                 |
| `IP`     | puesto a `0x10000000` (gestor de errores de la BIOS)                       |

Una instrucción que provoca un fallo no se completa: su destino queda
sin cambios.

Detalles de la pila (`CALL` es un apilado y `RET` un desapilado):

  * `PUSH`/`CALL` decrementan `SP` primero; solo si eso baja de 0 se produce un
    `StackOverflow`. Si `SP` apunta a otro sitio (p. ej., a la ROM) la escritura
    simplemente falla como `InvalidMemoryWrite`.

  * `POP`/`RET` leen primero (una dirección incorrecta es un `InvalidMemoryRead`)
    y luego incrementan `SP`; un `SP` más allá de la última palabra de la RAM es un
    `StackUnderflow`. Como `SP` empieza en la última palabra, un `RET` o
    `POP` sin nada apilado lee esa palabra y luego falla con
    `StackUnderflow`.

  * `PUSH SP` apila el valor que tenía `SP` *antes* del decremento.

Los saltos incorrectos se detectan tarde: `JMP`/`CALL`/`JT`/`JF`/`RET` a una
dirección ilegible tienen éxito, y el error lo provoca la *siguiente
lectura de instrucción*. En ese caso `R1` contiene la dirección incorrecta más uno, y
`R2`/`R3` siguen conteniendo la palabra y el inmediato del `JMP` (la instrucción
anterior).

Tras un error, la consola abandona el resto del fotograma actual: el
gestor de errores de la BIOS empieza a ejecutarse en el siguiente fotograma.

## Conjunto de instrucciones de Vircon32: vista por categorías

| salto / control | comparación | datos       | lógica        | aritmética    | matemática flotante |
| ------------- | ----------- | ------------- | ------------- | ------------- | --------------- |
| [HLT](#hlt)   | [IEQ](#ieq) | [MOV](#mov)   | [NOT](#not)   | [IADD](#iadd) | [FLR](#flr)     |
| [WAIT](#wait) | [INE](#ine) | [LEA](#lea)   | [AND](#and)   | [ISUB](#isub) | [CEIL](#ceil)   |
| [JMP](#jmp)   | [IGT](#igt) | [PUSH](#push) | [OR](#or)     | [IMUL](#imul) | [ROUND](#round) |
| [CALL](#call) | [IGE](#ige) | [POP](#pop)   | [XOR](#xor)   | [IDIV](#idiv) | [SIN](#sin)     |
| [RET](#ret)   | [ILT](#ilt) | [IN](#in)     | [BNOT](#bnot) | [IMOD](#imod) | [ACOS](#acos)   |
| [JT](#jt)     | [ILE](#ile) | [OUT](#out)   | [SHL](#shl)   | [ISGN](#isgn) | [ATAN2](#atan2) |
| [JF](#jf)     | [FEQ](#feq) | [MOVS](#movs) |               | [IMIN](#imin) | [LOG](#log)     |
|               | [FNE](#fne) | [SETS](#sets) |               | [IMAX](#imax) | [POW](#pow)     |
|               | [FGT](#fgt) | [CMPS](#cmps) |               | [IABS](#iabs) |                 |
|               | [FGE](#fge) | [CIF](#cif)   |               | [FADD](#fadd) |                 |
|               | [FLT](#flt) | [CFI](#cfi)   |               | [FSUB](#fsub) |                 |
|               | [FLE](#fle) | [CIB](#cib)   |               | [FMUL](#fmul) |                 |
|               |             | [CFB](#cfb)   |               | [FDIV](#fdiv) |                 |
|               |             |               |               | [FMOD](#fmod) |                 |
|               |             |               |               | [FSGN](#fsgn) |                 |
|               |             |               |               | [FMIN](#fmin) |                 |
|               |             |               |               | [FMAX](#fmax) |                 |
|               |             |               |               | [FABS](#fabs) |                 |

Encontrarás más información en el documento de especificación Section 3: The Processor
(CPU).

## Conjunto de instrucciones de Vircon32: vista detallada

Hay 64 códigos de operación de la CPU, y las instrucciones los codifican en 6 bits. No pueden
existir códigos de operación no válidos. HLT es el código de operación 0 por seguridad: si se
encuentra una instrucción vacía o no válida, la CPU detiene la ejecución.

| opcode | binario | mnemónico      | categoría  | operandos | descripción                    |
| ------ | ------ | --------------- | ---------- | -------- | ------------------------------- |
| 0x00   | 000000 | [HLT](#hlt)     | control    | 0        | detiene el procesamiento        |
| 0x01   | 000001 | [WAIT](#wait)   | control    | 0        | espera un nuevo fotograma       |
| 0x02   | 000010 | [JMP](#jmp)     | salto      | 1        | salto incondicional             |
| 0x03   | 000011 | [CALL](#call)   | salto      | 1        | llama a una subrutina           |
| 0x04   | 000100 | [RET](#ret)     | salto      | 0        | vuelve de una subrutina         |
| 0x05   | 000101 | [JT](#jt)       | salto      | 2        | salta si es verdadero (1)       |
| 0x06   | 000110 | [JF](#jf)       | salto      | 2        | salta si es falso (0)           |
| 0x07   | 000111 | [IEQ](#ieq)     | comparación | 2       | entero igual                    |
| 0x08   | 001000 | [INE](#ine)     | comparación | 2       | entero distinto                 |
| 0x09   | 001001 | [IGT](#igt)     | comparación | 2       | entero mayor que                |
| 0x0A   | 001010 | [IGE](#ige)     | comparación | 2       | entero mayor o igual que        |
| 0x0B   | 001011 | [ILT](#ilt)     | comparación | 2       | entero menor que                |
| 0x0C   | 001100 | [ILE](#ile)     | comparación | 2       | entero menor o igual que        |
| 0x0D   | 001101 | [FEQ](#feq)     | comparación | 2       | flotante igual                  |
| 0x0E   | 001110 | [FNE](#fne)     | comparación | 2       | flotante distinto               |
| 0x0F   | 001111 | [FGT](#fgt)     | comparación | 2       | flotante mayor que              |
| 0x10   | 010000 | [FGE](#fge)     | comparación | 2       | flotante mayor o igual que      |
| 0x11   | 010001 | [FLT](#flt)     | comparación | 2       | flotante menor que              |
| 0x12   | 010010 | [FLE](#fle)     | comparación | 2       | flotante menor o igual que      |
| 0x13   | 010011 | [MOV](#mov)     | datos      | 2        | copia datos                     |
| 0x14   | 010100 | [LEA](#lea)     | datos      | 2        | carga la dirección efectiva     |
| 0x15   | 010101 | [PUSH](#push)   | datos      | 1        | apila un dato en la pila        |
| 0x16   | 010110 | [POP](#pop)     | datos      | 1        | desapila un dato de la pila     |
| 0x17   | 010111 | [IN](#in)       | datos      | 2        | lee un dato desde un puerto     |
| 0x18   | 011000 | [OUT](#out)     | datos      | 2        | escribe un dato en un puerto    |
| 0x19   | 011001 | [MOVS](#movs)   | datos      | 0        | mueve una cadena                |
| 0x1A   | 011010 | [SETS](#sets)   | datos      | 0        | rellena una cadena              |
| 0x1B   | 011011 | [CMPS](#cmps)   | datos      | 1        | compara cadenas                 |
| 0x1C   | 011100 | [CIF](#cif)     | datos      | 1        | entero a flotante               |
| 0x1D   | 011101 | [CFI](#cfi)     | datos      | 1        | flotante a entero               |
| 0x1E   | 011110 | [CIB](#cib)     | datos      | 1        | entero a booleano               |
| 0x1F   | 011111 | [CFB](#cfb)     | datos      | 1        | flotante a booleano             |
| 0x20   | 100000 | [NOT](#not)     | lógica     | 1        | NOT a nivel de bits             |
| 0x21   | 100001 | [AND](#and)     | lógica     | 2        | AND a nivel de bits             |
| 0x22   | 100010 | [OR](#or)       | lógica     | 2        | OR inclusivo a nivel de bits    |
| 0x23   | 100011 | [XOR](#xor)     | lógica     | 2        | XOR a nivel de bits             |
| 0x24   | 100100 | [BNOT](#bnot)   | lógica     | 1        | NOT booleano                    |
| 0x25   | 100101 | [SHL](#shl)     | lógica     | 2        | desplazamiento a la izquierda   |
| 0x26   | 100110 | [IADD](#iadd)   | aritmética | 2        | suma entera                     |
| 0x27   | 100111 | [ISUB](#isub)   | aritmética | 2        | resta entera                    |
| 0x28   | 101000 | [IMUL](#imul)   | aritmética | 2        | multiplicación entera           |
| 0x29   | 101001 | [IDIV](#idiv)   | aritmética | 2        | división entera                 |
| 0x2A   | 101010 | [IMOD](#imod)   | aritmética | 2        | módulo entero                   |
| 0x2B   | 101011 | [ISGN](#isgn)   | aritmética | 1        | cambio de signo entero          |
| 0x2C   | 101100 | [IMIN](#imin)   | aritmética | 2        | mínimo entero                   |
| 0x2D   | 101101 | [IMAX](#imax)   | aritmética | 2        | máximo entero                   |
| 0x2E   | 101110 | [IABS](#iabs)   | aritmética | 1        | valor absoluto entero           |
| 0x2F   | 101111 | [FADD](#fadd)   | aritmética | 2        | suma flotante                   |
| 0x30   | 110000 | [FSUB](#fsub)   | aritmética | 2        | resta flotante                  |
| 0x31   | 110001 | [FMUL](#fmul)   | aritmética | 2        | multiplicación flotante         |
| 0x32   | 110010 | [FDIV](#fdiv)   | aritmética | 2        | división flotante               |
| 0x33   | 110011 | [FMOD](#fmod)   | aritmética | 2        | módulo flotante                 |
| 0x34   | 110100 | [FSGN](#fsgn)   | aritmética | 1        | cambio de signo flotante        |
| 0x35   | 110101 | [FMIN](#fmin)   | aritmética | 2        | mínimo flotante                 |
| 0x36   | 110110 | [FMAX](#fmax)   | aritmética | 2        | máximo flotante                 |
| 0x37   | 110111 | [FABS](#fabs)   | aritmética | 1        | valor absoluto flotante         |
| 0x38   | 111000 | [FLR](#flr)     | matemática flotante | 1 | suelo flotante                |
| 0x39   | 111001 | [CEIL](#ceil)   | matemática flotante | 1 | techo flotante                |
| 0x3A   | 111010 | [ROUND](#round) | matemática flotante | 1 | redondeo flotante             |
| 0x3B   | 111011 | [SIN](#sin)     | matemática flotante | 1 | seno flotante                 |
| 0x3C   | 111100 | [ACOS](#acos)   | matemática flotante | 1 | arco coseno flotante          |
| 0x3D   | 111101 | [ATAN2](#atan2) | matemática flotante | 2 | arco tangente flotante        |
| 0x3E   | 111110 | [LOG](#log)     | matemática flotante | 1 | logaritmo natural flotante    |
| 0x3F   | 111111 | [POW](#pow)     | matemática flotante | 2 | potencia flotante             |

Encontrarás más información en el documento de especificación Section 3: The Processor
(CPU).

## Registros de Vircon32

Vircon32 tiene 16 registros de propósito general y 3 registros internos.

Los registros de propósito general pueden contener un valor **entero** o un valor de **coma
flotante**; cuál de los dos lo decide la instrucción que opera sobre ellos (un registro no
tiene tipo). Todos son de 32 bits.

`R11`-`R13` los usan implícitamente [MOVS](#movs), [SETS](#sets) y
[CMPS](#cmps), y `R14`/`R15` las instrucciones de pila ([PUSH](#push),
[POP](#pop), [CALL](#call), [RET](#ret)); evita guardar otros valores en
ellos a lo largo de esas instrucciones. Tras un reinicio, `SP` y `BP` contienen ambos
`0x003FFFFF`, la última palabra de la RAM. El ensamblador acepta indistintamente `R11`-`R15` o
los nombres alias.

### Registros de propósito general

| Registro | Binario | Alias | Descripción                  |
| -------- | ------ | ----- | ----------------------------- |
| `R0`     | `0000` |       |                               |
| `R1`     | `0001` |       |                               |
| `R2`     | `0010` |       |                               |
| `R3`     | `0011` |       |                               |
| `R4`     | `0100` |       |                               |
| `R5`     | `0101` |       |                               |
| `R6`     | `0110` |       |                               |
| `R7`     | `0111` |       |                               |
| `R8`     | `1000` |       |                               |
| `R9`     | `1001` |       |                               |
| `R10`    | `1010` |       |                               |
| `R11`    | `1011` | `CR`  | cadenas: registro contador    |
| `R12`    | `1100` | `SR`  | cadenas: registro de origen   |
| `R13`    | `1101` | `DR`  | cadenas: registro de destino  |
| `R14`    | `1110` | `BP`  | pila: puntero base (base)     |
| `R15`    | `1111` | `SP`  | pila: puntero de pila (cima)  |

### Registros internos

Los registros internos de Vircon32 se usan en el funcionamiento del sistema
y el usuario no puede acceder a ellos directamente desde la programación. Algunos de
estos registros pueden verse afectados por las acciones realizadas.

| Registro              | Descripción                                          |
| --------------------- | ---------------------------------------------------- |
| `InstructionPointer`  | dirección donde la CPU lee la siguiente instrucción  |
| `InstructionRegister` | guarda la última instrucción leída (la que se ejecuta) |
| `ImmediateValue`      | si `immflag` está activo, aquí se coloca ese valor   |

Las instrucciones de **salto** ([JMP](#jmp), [CALL](#call), [RET](#ret),
[JT](#jt), [JF](#jf)) redirigen el flujo del programa modificando el
**InstructionPointer** (en lugar de pasar sin más a la siguiente instrucción de la
secuencia). Cuando una instrucción se ejecuta, el InstructionPointer
ya apunta más allá de ella (y más allá de su palabra de inmediato, si la tiene): esa es la
dirección que guarda [CALL](#call).

Toda instrucción que acepta un valor **Immediate** lo carga en este
registro interno **ImmediateValue**.

Ante un [error de la CPU](#códigos-de-error-de-la-cpu), los tres registros internos son lo que
se comunica en `R1`-`R3`.

### Operaciones de pila

La pila es una estrategia cómoda y muy usada en la CPU. Se basa
en el seguimiento de una región de memoria que, por lo demás, no se usa (o que se cuida
mucho de evitar conflictos), situada normalmente al final de un rango direccionable de
la RAM. Tiene dos componentes: la base de la pila y la cima de la
pila.

Cuando apilas un elemento con [PUSH](#push), el registro puntero de pila
(**SP**) se decrementa en una palabra y el valor deseado se guarda en la
posición de memoria que contiene.

Cuando desapilas un elemento con [POP](#pop), se obtiene el valor de memoria en la
posición actual guardada en el registro puntero de pila (**SP**) y
luego el registro puntero de pila (**SP**) se incrementa en una
palabra.

Así que **SP siempre apunta a la palabra apilada más recientemente**. SP empieza en
`0x003FFFFF` (la última palabra de la RAM) y se decrementa *antes* de la
escritura, de modo que el primer apilado cae en `0x003FFFFE`. [CALL](#call) apila la
dirección de la siguiente instrucción y [RET](#ret) la desapila en el
InstructionPointer. Ninguna instrucción toca `BP`: es solo una convención
para los marcos de pila (consulta [Convención de llamada](#convención-de-llamada)).

### Operaciones de cadena

En un pequeño subconjunto de instrucciones, pensadas normalmente para operaciones
sobre cadenas (en el sentido de C: una cadena es un array de valores individuales),
los registros CR/SR/DR sirven para facilitar operaciones iterativas sobre
datos.

Las tres instrucciones que usan esta funcionalidad en Vircon32 son
[MOVS](#movs), [SETS](#sets) y [CMPS](#cmps).

| Registro | Papel                | MOVS            | SETS            | CMPS            |
| -------- | -------------------- | --------------- | --------------- | --------------- |
| `CR`     | contador (`R11`)     | número de repeticiones | número de repeticiones | número de repeticiones |
| `SR`     | origen (`R12`)       | dirección de origen | **valor** que se guarda | dirección con la que se compara |
| `DR`     | destino (`R13`)      | dirección de destino | dirección de destino | dirección comparada |

Uso típico (copiar 100 palabras y luego poner a cero 50):

```
    mov   SR, _source            ; dirección desde la que se copia
    mov   DR, 0x00000100         ; dirección a la que se copia
    mov   CR, 100                ; número de palabras
    movs

    mov   SR, 0                  ; el valor que se guarda
    mov   DR, 0x00000200
    mov   CR, 50
    sets
```

Las instrucciones dejan `SR`, `DR` y `CR` modificados (avanzados y
descontados), así que vuelve a cargarlos antes de cada uso. Un `CR` de 0 (o negativo) sigue
moviendo **una** palabra, no ninguna: protege las operaciones de longitud cero con un
[JF](#jf) previo.

### Convención de llamada

El lenguaje ensamblador no tiene el concepto de función; [CALL](#call) y
[RET](#ret) solo guardan y restauran la dirección de retorno. El compilador de C
oficial (y [v32cc]) siguen esta convención, que el ensamblador escrito a mano
debería compartir para poder llamar al código compilado y ser llamado por él:

  * `R0`-`R10` son temporales; **el valor de retorno vuelve en `R0`**.
  * **Ningún registro sobrevive a una llamada.** El llamador guarda lo que aún necesite
    (en su propio marco); la función llamada nunca tiene que guardar nada.
  * Los argumentos se pasan por la pila. El llamador reserva espacio, guarda el
    argumento *i* en `[SP+i]` y llama. Dentro de la función llamada, con el prólogo
    estándar, el argumento *i* está en `[BP+2+i]`, la dirección de retorno en `[BP+1]`,
    y las variables locales en `[BP-1]` y por debajo.
  * Marco: `push BP` / `mov BP, SP` / `isub SP, N`; epílogo: `mov SP, BP` /
    `pop BP` / `ret`. El llamador elimina el espacio de sus argumentos tras la llamada.
  * Una función que devuelve una struct recibe un primer argumento oculto: un puntero
    al búfer del llamador.
  * Todo es una palabra: `char`, `short`, `int` y los punteros ocupan una
    palabra (`sizeof(int) == 1`). En el dialecto oficial `NULL` es `-1`, así que un
    puntero sin inicializar (0) *no* es nulo.

```
; int add(int a, int b)
_add:
    push  BP
    mov   BP, SP
    mov   R0, [BP+2]            ; a
    mov   R1, [BP+3]            ; b
    iadd  R0, R1                ; resultado en R0
    mov   SP, BP
    pop   BP
    ret

; ... llamador: add(3, 4)
    isub  SP, 2                 ; espacio para dos argumentos
    mov   R0, 3
    mov   [SP], R0
    mov   R0, 4
    mov   [SP+1], R0
    call  _add
    iadd  SP, 2                 ; el resultado está en R0
```

El código de arranque de [v32cc] es `call main` seguido de `hlt`.

## Indicadores de control

Los indicadores de control de la CPU la detienen en situaciones concretas, interrumpiendo
el funcionamiento normal.

| Nombre     | Descripción                                          |
| ---------- | ---------------------------------------------------- |
| `HaltFlag` | detiene la CPU hasta un reinicio o un apagado y encendido |
| `WaitFlag` | detiene la CPU hasta que empiece el siguiente fotograma |

Los indicadores valen 0 cuando están desactivados y 1 cuando están activos.

## Señales de control

| señal    | descripción                                                       |
| -------- | ----------------------------------------------------------------- |
| `Reset`  | se reinician los indicadores Halt/Wait y los registros; BP, SP = `0x003FFFFF`, IP = `0x10000004` (inicio de la BIOS) |
| `Frame`  | se desactiva el indicador Wait                                    |
| `Cycle`  | si hay indicadores de control activos, no hace nada; si no, ejecuta un ciclo de instrucción |

Un reinicio (y el encendido) pone `R0`-`R15` a cero (salvo `SP`/`BP`),
**pone a cero toda la RAM**, reinicia el RNG, los contadores del temporizador, la GPU y la
SPU a los valores por defecto de sus tablas de puertos, y selecciona el mando 0. No
toca el cartucho, la tarjeta de memoria ni qué mandos están conectados.

### Cómo se ejecuta un fotograma

La consola se ejecuta fotograma a fotograma (60 por segundo):

  1. **Inicio del fotograma**: los contadores del temporizador avanzan (`TIM_FrameCounter`
     se incrementa, `TIM_CycleCounter` = 0, el reloj avanza cada 60 fotogramas), se
     desactiva el indicador de espera de la CPU, se recarga `GPU_RemainingPixels` de la GPU,
     la SPU produce el audio de este fotograma y hace avanzar sus canales, y se
     capturan los estados de los mandos para este fotograma.
  2. **Ejecución de la CPU**: las instrucciones se ejecutan, una por ciclo (el contador de ciclos se
     incrementa *antes* de cada una), hasta que han pasado `CyclesPerFrame` = 250,000 ciclos,
     o la CPU ejecuta [WAIT](#wait) o [HLT](#hlt), o se produce un error de la
     CPU. Un fotograma que termina antes no hace más largo el siguiente.
  3. **Fin del fotograma**: una tarjeta de memoria modificada se vuelve a escribir en su archivo.

Dos consecuencias: un programa que dedica más de 250,000 ciclos entre
`WAIT`s pierde la cadencia de 60 FPS (el trabajo se arrastra al siguiente
fotograma), y todo lo que un programa hace en un fotograma (dibujar, comandos de
sonido) se ve como un único lote.

## Mapa de memoria de Vircon32

| Nombre                          | Dirección  | Descripción                                  |
| ------------------------------- | ---------- | -------------------------------------------- |
| RAMFirstAddress                 | 0x00000000 | memoria de lectura/escritura (16MB, 4MW)     |
| dirección inicial de la pila    | 0x003FFFFF | valor de SP/BP tras el reinicio (crece hacia abajo) |
| última dirección de la RAM      | 0x003FFFFF | último desplazamiento direccionable de la RAM |
| BiosProgramROMFirstAddress      | 0x10000000 | BIOS de Vircon32 (4MB, 1MW)                  |
| dirección del gestor de errores de la BIOS | 0x10000000 | inicio de la lógica del gestor de errores |
| dirección de inicio del programa de la BIOS | 0x10000004 | inicio de la lógica principal de la BIOS |
| última dirección de la BIOS     | 0x100FFFFF | último desplazamiento direccionable de la BIOS |
| CartridgeProgramROMFirstAddress | 0x20000000 | primer desplazamiento de CART (512MB, 128MW) |
| última dirección de CART        | 0x27FFFFFF | último desplazamiento direccionable de CART  |
| MemoryCardRAMFirstAddress       | 0x30000000 | primer desplazamiento de MEMCARD (1MB, 256kW) |
| última dirección de MEMCARD     | 0x3003FFFF | último desplazamiento direccionable de MEMCARD |

La página se selecciona mediante los **bits 28-29 de la dirección** (`0` RAM, `1` BIOS, `2`
CART, `3` MEMCARD); los bits 30-31 se ignoran, así que `0x40000000` se lee como
`0x00000000`, `0x90000000` como `0x10000000`, etc. Los 28 bits
restantes son el desplazamiento dentro de la página; una posición más allá del final del
contenido de la página es un acceso no válido. Las páginas BIOS y CART solo son tan grandes como
la ROM del programa cargado (un programa que lee más allá de su propia última palabra obtiene
`InvalidMemoryRead`). La RAM y la tarjeta de memoria son de lectura/escritura; **BIOS y
CART son de solo lectura** (una escritura provoca `InvalidMemoryWrite`). Sin un
cartucho o una tarjeta de memoria insertados, esa página no es accesible; consulta
`CAR_Connected` y `MEM_Connected`. El programa se ejecuta directamente desde la
página CART, así que `LEA`/`MOV` de una etiqueta de código o de datos da una dirección en
`0x2xxxxxxx`.

# IOPorts

## Distribución de los IOPorts de Vircon32

| Dirección | ID de Vircon32              | Descripción                    |
| --------- | --------------------------- | ------------------------------ |
| `0x000` | [TIM_FirstPort](#time)      | funciones relacionadas con el tiempo |
| `0x100` | [RNG_FirstPort](#rng)       | generador de números aleatorios |
| `0x200` | [GPU_FirstPort](#gpu)       | gráficos                       |
| `0x300` | [SPU_FirstPort](#spu)       | procesamiento de sonido        |
| `0x400` | [INP_FirstPort](#input)     | entrada (mandos de juego)      |
| `0x500` | [CAR_FirstPort](#cartridge) | interfaz del cartucho          |
| `0x600` | [MEM_FirstPort](#memcard)   | tarjeta de memoria             |

NOTA: el `Mode` de acceso es `R` (lectura, *Read*), `W` (escritura, *Write*) o `R/W` (lectura y
escritura).

## TIME

| Modo | Puerto  | Nombre             | Descripción                          |
| ---- | ------- | ------------------ | ------------------------------------ |
| `R`  | `0x000` | `TIM_CurrentDate`  | obtiene la fecha actual              |
| `R`  | `0x001` | `TIM_CurrentTime`  | obtiene la hora actual               |
| `R`  | `0x002` | `TIM_FrameCounter` | obtiene el número de fotograma actual |
| `R`  | `0x003` | `TIM_CycleCounter` | obtiene el número de ciclo actual    |

Encontrarás más información en el documento de especificación Section 7: Other Console
Components.

  * `TIM_CurrentDate`: el año en los 16 bits altos, **los días transcurridos del año**
    en los 16 bits bajos: **0 es el 1 de enero**, 31 es el 1 de febrero. Avanza
    a medianoche y vuelve al día 0 del año siguiente.
  * `TIM_CurrentTime`: segundos transcurridos desde las 00:00 del día actual (0-86399).
  * `TIM_FrameCounter`: fotogramas desde el encendido o el reinicio (60 por segundo). El
    contador se incrementa *al empezar un fotograma*, así que vale **1** durante todo el
    primer fotograma de ejecución.
  * `TIM_CycleCounter`: ciclos transcurridos **dentro del fotograma actual**. Se
    incrementa antes de que se ejecute cada instrucción (cada instrucción, y cada palabra
    de un [MOVS](#movs)/[SETS](#sets)/[CMPS](#cmps), es un ciclo), así que la primera
    instrucción de un fotograma lee **1**. Vuelve a 0 en cada fotograma. Un
    [WAIT](#wait) consume el resto del fotograma.

Un programa dispone de `CyclesPerFrame` = 250,000 ciclos por fotograma para hacer su
trabajo; usa [WAIT](#wait) una vez por fotograma para acompasar un bucle de juego a 60 FPS.

### formato binario

![Representación binaria de la fecha y la hora de V32](images/V32_datetime.png)

### ejemplo: obtener el número de fotograma actual

```
    IN R0,  TIM_FrameCounter    ; carga el número de fotograma actual en R0
```

## RNG

| Modo  | Puerto  | Nombre             | Descripción                             |
| ----- | ------- | ------------------ | --------------------------------------- |
| `R`   | `0x100` | `RNG_CurrentValue` | obtiene un valor pseudoaleatorio del RNG |
| `W`   | `0x100` | `RNG_CurrentValue` | siembra el generador de números aleatorios |

El generador es un generador congruencial lineal (las constantes de `minstd_rand`
de C++11): el valor leído es el valor *actual*, tras lo cual el
generador avanza con `next  =  (current  * 48271)  mod  2147483647`.
En consecuencia:

  * tras un reinicio, los primeros valores leídos son `1, 48271, 182605794, 1291394886,
    1914720637, 2078669041, ...` (el valor inicial es 1);
  * todos los valores están en el intervalo de 1 a 2147483646 (nunca negativos, nunca 0);
  * escribir una semilla fija el valor actual, con su bit de signo a cero; una semilla de
    `0` se ignora (bloquearía el generador en 0). Sembrar con 12345
    hace que las siguientes lecturas sean `12345, 595905495, 1558181227, ...`;
  * los bits bajos de un LCG son débiles: es preferible `IMOD` por una cantidad pequeña antes que `AND`
    con una máscara.

## GPU

| Modo  | Puerto  | Nombre                | valor inicial  | mínimo    | máximo    |
| ----- | ------- | --------------------- | -------------- | --------- | --------- |
| `W`   | `0x200` | `GPU_Command`         | `n/a`          | `0x10`    | `0x14`    |
| `R`   | `0x201` | `GPU_RemainingPixels` | `2073600`      | `-1`      | `2073600` |
| `R/W` | `0x202` | `GPU_ClearColor`      | `0xFF000000`   | `range`   | `range`   |
| `R/W` | `0x203` | `GPU_MultiplyColor`   | `0xFFFFFFFF`   | `range`   | `range`   |
| `R/W` | `0x204` | `GPU_ActiveBlending`  | `0x20 (alpha)` | `0x20`    | `0x22`    |
| `R/W` | `0x205` | `GPU_SelectedTexture` | `-1 (BIOS)`    | `-1`      | `255*`    |
| `R/W` | `0x206` | `GPU_SelectedRegion`  | `0`            | `0`       | `4095`    |
| `R/W` | `0x207` | `GPU_DrawingPointX`   | `0`            | `-1000`   | `1640`    |
| `R/W` | `0x208` | `GPU_DrawingPointY`   | `0`            | `-1000`   | `1360`    |
| `R/W` | `0x209` | `GPU_DrawingScaleX`   | `1.0`          | `-1024.0` | `1024.0`  |
| `R/W` | `0x20A` | `GPU_DrawingScaleY`   | `1.0`          | `-1024.0` | `1024.0`  |
| `R/W` | `0x20B` | `GPU_DrawingAngle`    | `0.0`          | `-1024.0` | `1024.0`  |
| `R/W` | `0x20C` | `GPU_RegionMinX`      | `0`            | `0`       | `1023`    |
| `R/W` | `0x20D` | `GPU_RegionMinY`      | `0`            | `0`       | `1023`    |
| `R/W` | `0x20E` | `GPU_RegionMaxX`      | `0`            | `0`       | `1023`    |
| `R/W` | `0x20F` | `GPU_RegionMaxY`      | `0`            | `0`       | `1023`    |
| `R/W` | `0x210` | `GPU_RegionHotspotX`  | `0`            | `-1024`   | `2047`    |
| `R/W` | `0x211` | `GPU_RegionHotspotY`  | `0`            | `-1024`   | `2047`    |

NOTA: `range` se refiere a todo el rango RGBA posible. Los colores son
`0xAABBGGRR` (consulta [Formato binario del color de la GPU](#formato-binario-del-color-de-la-gpu)),
así que el color de borrado inicial `0xFF000000` es negro opaco.

NOTA: **las escrituras nunca provocan errores por valores incorrectos**: los valores fuera de rango
se *recortan* o se *ignoran* (el puerto conserva su valor anterior), como
sigue.

| Puerto                                | Un valor incorrecto se...                                  |
| ------------------------------------- | ---------------------------------------------------------- |
| `GPU_Command`                         | ignora si no es uno de los cinco comandos                  |
| `GPU_ActiveBlending`                  | ignora si no está entre 0x20 y 0x22                        |
| `GPU_SelectedTexture`                 | ignora si es menor que -1 o no es una textura existente del cartucho |
| `GPU_SelectedRegion`                  | ignora si está fuera de 0-4095                             |
| `GPU_DrawingPointX` / `Y`             | recorta a -1000..1640 / -1000..1360                        |
| `GPU_DrawingScaleX` / `Y`, `GPU_DrawingAngle` | recorta a -1024.0..1024.0; NaN e infinito se ignoran |
| `GPU_RegionMinX/Y`, `GPU_RegionMaxX/Y`| recorta a 0..1023                                          |
| `GPU_RegionHotspotX` / `Y`            | recorta a -1024..2047                                      |

Estos mismos rangos son la razón de los límites que muestra la tabla anterior. (Solo
`GPU_RemainingPixels` rechaza una escritura, con `InvalidPortWrite`, y
`GPU_Command` una lectura, con `InvalidPortRead`).

NOTA: `GPU_DrawingScaleX`, `GPU_DrawingScaleY` y `GPU_DrawingAngle` son
**flotantes** (escribe su patrón de bits: `OUT  GPU_DrawingScaleX, 2.0`); el
ángulo está en radianes y, como la Y de la pantalla crece hacia abajo, un ángulo
positivo gira en **sentido horario**. Una escala negativa voltea la imagen. Todos los demás
puertos de la GPU son enteros. Las coordenadas están en píxeles desde la esquina
superior izquierda de la pantalla de 640x360, y pueden quedar fuera de ella (el dibujo se
recorta).

NOTA: para algunos recursos, como las `textures`, el límite superior depende de
cuántas texturas se configuraron para el cartucho. Este valor indica
el máximo técnico posible. Sin texturas en CART, o sin CART cargado,
se limita a la BIOS.

Encontrarás más información en el documento de especificación Part 4: The Graphics Chip
(GPU).

### Comandos de la GPU

Comandos que se pueden enviar a la GPU:

| Valor  | Nombre                            | Descripción                                          |
| ------ | --------------------------------- | ---------------------------------------------------- |
| `0x10` | `GPUCommand_ClearScreen`          | borra la pantalla con el color actual                |
| `0x11` | `GPUCommand_DrawRegion`           | dibuja una región: sin rotación, sin zoom            |
| `0x12` | `GPUCommand_DrawRegionZoomed`     | dibuja una región: sin rotación, con zoom            |
| `0x13` | `GPUCommand_DrawRegionRotated`    | dibuja una región: con rotación, sin zoom            |
| `0x14` | `GPUCommand_DrawRegionRotozoomed` | dibuja una región: con rotación, con zoom            |

### Comandos del puerto de mezcla activa de la GPU

Mezcla activa:

| Valor  | Nombre                     | Descripción                                          |
| ------ | -------------------------- | ---------------------------------------------------- |
| `0x20` | `GPUBlendingMode_Alpha`    | el valor por defecto: el canal alfa como transparencia |
| `0x21` | `GPUBlendingMode_Add`      | suma colores: efecto de luz, "linear dodge"          |
| `0x22` | `GPUBlendingMode_Subtract` | resta colores: efecto de sombra, "difference"        |

### Formato binario del color de la GPU

![Representación binaria del color de la GPU de V32](images/V32_GPU_color.png)

| 31-24 | 23-16 | 15-8  | 7-0   |
| ----- | ----- | ----- | ----- |
| alfa  | azul  | verde | rojo  |

Cada componente puede tomar valores de 0x00 a 0xFF (0-255). Los
colores se *escriben* por convención como RGBA, pero como las palabras son little
endian, el valor real es **`0xAABBGGRR`**: el rojo es el byte *más bajo*.
Por ejemplo:

| color       | valor        |
| ----------- | ------------ |
| negro       | `0xFF000000` |
| blanco      | `0xFFFFFFFF` |
| rojo        | `0xFF0000FF` |
| verde       | `0xFF00FF00` |
| azul        | `0xFFFF0000` |
| transparente | alfa `0x00` |

`GPU_MultiplyColor` multiplica cada componente de cada píxel dibujado
(el blanco, `0xFFFFFFFF`, es neutro; úsalo para teñir o atenuar; p. ej.,
`0x80FFFFFF` dibuja semitransparente).

### Texturas y regiones de la GPU

Una textura es una imagen de 1024x1024 que guarda la GPU (hasta 256 vienen del
cartucho; la textura **-1** es la textura de la BIOS). Nada se dibuja directamente
desde una textura: primero defines una **región** (un rectángulo de ella, más un
punto de anclaje), y luego la seleccionas y la dibujas:

```
    out   GPU_SelectedTexture, 0       ; textura 0 del cartucho
    out   GPU_SelectedRegion,  5       ; región 5 de esa textura (0-4095)
    out   GPU_RegionMinX,      0       ; el rectángulo, inclusivo
    out   GPU_RegionMinY,      0
    out   GPU_RegionMaxX,      31
    out   GPU_RegionMaxY,      31
    out   GPU_RegionHotspotX,  16      ; el punto de la región que se coloca en el
    out   GPU_RegionHotspotY,  16      ; punto de dibujo (aquí: su centro)
    out   GPU_DrawingPointX,   320
    out   GPU_DrawingPointY,   180
    out   GPU_Command, GPUCommand_DrawRegion
```

Los puertos `GPU_Region*` siempre se refieren a la textura y la región
seleccionadas en ese momento. El escalado y luego la rotación se aplican alrededor del punto de anclaje.
Los límites de una región son inclusivos, así que una región mide `abs(Max -  Min) + 1` píxeles
de ancho; dar `Min  > Max` **refleja** la imagen en ese eje, y una
escala negativa también la voltea. Cada textura tiene sus propias 4096 regiones, y
cada región conserva su configuración cuando cambias a otra y vuelves. Las regiones del
cartucho no tienen contenido definido al arrancar: defínelas antes de dibujar.
Las regiones de la fuente de la BIOS las define el propio código de arranque de la BIOS, así que
existen cuando arranca un cartucho, pero solo porque la BIOS se ejecutó antes.

### Presupuesto de píxeles de la GPU

En cada fotograma, la GPU puede dibujar un número limitado de píxeles:
`GPUPixelCapacityPerFrame` = 9 x 640 x 360 = 2,073,600.
`GPU_RemainingPixels` empieza cada fotograma con ese valor y cada comando
gasta de él:

  * un dibujo cuesta el ancho x alto de la región (recortado al tamaño de la
    pantalla), x(1 + 0.15 si tiene zoom + 0.25 si está rotado), donde el tamaño de una
    región con zoom se multiplica primero por su escala;
  * `GPUCommand_ClearScreen` cuesta media pantalla (la "penalización" de `-0.50` es
    relativa al coste de pantalla completa de 1.0). Ten en cuenta que un borrado no es más que un
    rectángulo de pantalla completa en el color de borrado dibujado con el **modo de mezcla
    activo**: con un color de borrado translúcido, o con la mezcla `Add`/`Subtract`
    activa, se mezcla con el fotograma anterior en lugar de sustituirlo;
  * una vez agotado el presupuesto, `GPU_RemainingPixels` lee **-1** y los comandos
    siguientes de ese fotograma no dibujan nada. El presupuesto se recarga al inicio
    del siguiente fotograma.

Lee `GPU_RemainingPixels` para saber si un fotograma ha dibujado
demasiado.

### Mezcla

Para un píxel de origen `S` (el color de la textura multiplicado por `GPU_MultiplyColor`, por
componente) con alfa `A` sobre el píxel de pantalla existente `D`:

| Modo       | Resultado por componente de color                              |
| ---------- | -------------------------------------------------------------- |
| `Alpha`    | `S * A + D * (1 - A)`                                          |
| `Add`      | `D + S * A`                                                    |
| `Subtract` | `D - S * A`                                                    |

Los resultados se recortan a 0-255. Las texturas se muestrean con filtrado de vecino más
cercano (sin suavizado), también cuando se escalan.

### Texto de la BIOS

La textura de la BIOS contiene una fuente cuyo número de región es el código del carácter
(consulta [Fuente de la BIOS](#fuente-de-la-bios)); cada carácter mide **10 x 20** píxeles.
Imprimir texto consiste, por tanto, en seleccionar la textura -1 y luego, para cada carácter,
seleccionar la región igual a su código, dibujarla en x y avanzar x en 10. El
salto de línea y el retorno de carro corren a cargo de tu código (el programa de ejemplo
de arriba muestra el bucle).

## SPU

| Modo  | Puerto  | Nombre                     | valor inicial | mínimo | máximo       |
| ----- | ------- | -------------------------- | ------------- | ------ | ------------ |
| `W`   | `0x300` | `SPU_Command`              | `n/a`         | `0x30` | `0x35`       |
| `R/W` | `0x301` | `SPU_GlobalVolume`         | `1.0`         | `0.0`  | `2.0`        |
| `R/W` | `0x302` | `SPU_SelectedSound`        | `-1 (BIOS)`   | `-1`   | `1023*`      |
| `R/W` | `0x303` | `SPU_SelectedChannel`      | `0`           | `0`    | `15`         |
| `R`   | `0x304` | `SPU_SoundLength`          | `sndlength`   | `1`    | `268435455*` |
| `R/W` | `0x305` | `SPU_SoundPlayWithLoop`    | `false`       | `bool` | `bool`       |
| `R/W` | `0x306` | `SPU_SoundLoopStart`       | `0`           | `0`    | `268435455*` |
| `R/W` | `0x307` | `SPU_SoundLoopEnd`         | `sndlength-1` | `0`    | `268435455*` |
| `R`   | `0x308` | `SPU_ChannelState`         | `0x40`        | `0x40` | `0x42`       |
| `R/W` | `0x309` | `SPU_ChannelAssignedSound` | `-1`          | `-1`   | `last sound` |
| `R/W` | `0x30A` | `SPU_ChannelVolume`        | `0.5`         | `0.0`  | `8.0`        |
| `R/W` | `0x30B` | `SPU_ChannelSpeed`         | `1.0`         | `0.0`  | `128.0`      |
| `R/W` | `0x30C` | `SPU_ChannelLoopEnabled`   | `false`       | `bool` | `bool`       |
| `R/W` | `0x30D` | `SPU_ChannelPosition`      | `0`           | `0`    | `snd len-1`  |

NOTA: algunos límites superiores de recursos, como el de `SPU_SelectedSound`, dependen
de los sonidos configurados en el CART. Este valor indica el
máximo técnico posible.

Encontrarás más información en el documento de especificación Part 5: The Sound Chip
(SPU).

Cómo se organiza la SPU: los **sonidos** son los recursos de audio (hasta
1024 del cartucho, más el sonido de la BIOS, id -1); los **canales**
(16) los reproducen. Los puertos `SPU_Sound*` configuran el *sonido seleccionado*
(`SPU_SelectedSound`) y los puertos `SPU_Channel*` configuran el
*canal seleccionado* (`SPU_SelectedChannel`). Para reproducir un sonido:

```
    out   SPU_SelectedChannel,     0        ; elige el canal 0
    out   SPU_ChannelAssignedSound, 3       ; reproducirá el sonido 3
    out   SPU_ChannelVolume,       1.0      ; flotante, 0.0 - 8.0
    out   SPU_ChannelSpeed,        1.0      ; flotante, 1.0 = tono normal
    out   SPU_SelectedSound,       3        ; la repetición es una propiedad del sonido...
    out   SPU_SoundPlayWithLoop,   1        ; ...que se copia al canal al reproducir
    out   SPU_Command, SPUCommand_PlaySelectedChannel
```

  * Las longitudes y posiciones (`SPU_SoundLength`, `SPU_SoundLoopStart/End`,
    `SPU_ChannelPosition`) son **enteros contados en muestras**; los puertos de volumen y
    velocidad son flotantes.
  * El audio es estéreo de 16 bits a 44,100 muestras por segundo: 735 muestras por
    fotograma (consulta [Formato binario de la SPU](#formato-binario-de-la-spu)).
  * `SPU_ChannelState` es de solo lectura; un canal vuelve a `Stopped` (con la posición
    de nuevo en 0) cuando un sonido sin repetición llega a su final.
  * **Repetición**: al hacer `Play` sobre un canal detenido o en reproducción, el
    `SPU_ChannelLoopEnabled` del canal se **sobrescribe** con el
    `SPU_SoundPlayWithLoop` del sonido, y la posición vuelve a 0 (un redisparo).
    Reproducir un canal *en pausa* (que es también lo que hace `ResumeAllChannels`) simplemente lo reanuda. Aun así, puedes cambiar
    `SPU_ChannelLoopEnabled` mientras se reproduce. Los puntos de repetición son índices de muestra
    inclusivos, y se impone `LoopStart <= LoopEnd` (para que la repetición tenga efecto hace falta
    `LoopEnd > LoopStart`).
  * `SPU_ChannelAssignedSound` solo se puede cambiar mientras el canal está
    **detenido**; en caso contrario, la escritura se ignora sin aviso.
  * Igual que con la GPU, los valores incorrectos no provocan errores: un
    `SPU_SelectedSound`/`SPU_SelectedChannel`/`SPU_ChannelAssignedSound` no válido se
    ignora; el volumen, la velocidad y las posiciones se recortan (`SPU_GlobalVolume`
    0-2, `SPU_ChannelVolume` 0-8, `SPU_ChannelSpeed` 0-128, posiciones y puntos de
    repetición a la longitud del sonido); NaN e infinito se ignoran. Solo fallan
    `SPU_Command` (lectura) y los puertos de solo lectura (escritura).
  * El volumen final de un canal es `SPU_GlobalVolume * SPU_ChannelVolume`.
    Una lectura de `SPU_ChannelPosition` da la parte entera de la posición (el
    canal avanza en realidad `SPU_ChannelSpeed` muestras por cada muestra de salida,
    una cantidad fraccionaria).
  * El sonido se produce fotograma a fotograma, al **empezar** cada uno: los comandos que
    envías durante un fotograma se oyen a partir del siguiente, y la posición de un canal
    avanza el equivalente a 735 muestras de golpe entre fotogramas.

### Comandos de la SPU

Comandos para la SPU:

| Valor  | Nombre                            | Descripción                                          |
| ------ | --------------------------------- | ---------------------------------------------------- |
| `0x30` | `SPUCommand_PlaySelectedChannel`  | si está en pausa, lo reanuda; si se reproduce, lo redispara |
| `0x31` | `SPUCommand_PauseSelectedChannel` | lo pone en pausa; sin efecto si el canal está inactivo |
| `0x32` | `SPUCommand_StopSelectedChannel`  | la posición se rebobina al inicio del sonido         |
| `0x33` | `SPUCommand_PauseAllChannels`     | aplica PauseChannel a todos los canales              |
| `0x34` | `SPUCommand_ResumeAllChannels`    | aplica PlayChannel a todos los canales en pausa      |
| `0x35` | `SPUCommand_StopAllChannels`      | aplica StopChannel a todos los canales               |

### Estados de los canales de la SPU

Estados de los canales de sonido:

| Valor  | Nombre                    | Descripción                                               |
| ------ | ------------------------- | --------------------------------------------------------- |
| `0x40` | `SPUChannelState_Stopped` | canal sin reproducir; empezará de nuevo al reproducir     |
| `0x41` | `SPUChannelState_Paused`  | canal en pausa; reanudará la reproducción al reproducir   |
| `0x42` | `SPUChannelState_Playing` | canal reproduciendo, hasta que su sonido termine          |

### Formato binario de la SPU

![Representación binaria de una muestra de la SPU de V32](images/V32_SPU_sample.png)

| 31-24  | 23-16  | 15-8   | 7-0    |
| ------ | ------ | ------ | ------ |
| muestra | muestra | muestra | muestra |
| derecha | derecha | izquierda | izquierda |
| (alta) | (baja) | (alta) | (baja) |

La muestra de cada canal es un valor **de 16 bits con signo**; la muestra izquierda está en
la media palabra baja y la muestra derecha en la alta.

## INPUT

| Modo  | Puerto  | Nombre                   | Descripción                                 |
| ----- | ------- | ------------------------ | ------------------------------------------- |
| `R/W` | `0x400` | `INP_SelectedGamepad`    | obtiene/fija el mando seleccionado (0-3)    |
| `R`   | `0x401` | `INP_GamepadConnected`   | estado de conexión del mando                |
| `R`   | `0x402` | `INP_GamepadLeft`        | entrada del botón `Left`                    |
| `R`   | `0x403` | `INP_GamepadRight`       | entrada del botón `Right`                   |
| `R`   | `0x404` | `INP_GamepadUp`          | entrada del botón `Up`                      |
| `R`   | `0x405` | `INP_GamepadDown`        | entrada del botón `Down`                    |
| `R`   | `0x406` | `INP_GamepadButtonStart` | entrada del botón `Start` (ENTER)           |
| `R`   | `0x407` | `INP_GamepadButtonA`     | entrada del botón `A` (X en el teclado)     |
| `R`   | `0x408` | `INP_GamepadButtonB`     | entrada del botón `B` (Z en el teclado)     |
| `R`   | `0x409` | `INP_GamepadButtonX`     | entrada de la tecla `X` (S en el teclado)   |
| `R`   | `0x40A` | `INP_GamepadButtonY`     | entrada de la tecla `Y` (A en el teclado)   |
| `R`   | `0x40B` | `INP_GamepadButtonL`     | entrada de la tecla `L` (Q en el teclado)   |
| `R`   | `0x40C` | `INP_GamepadButtonR`     | entrada de la tecla `R` (W en el teclado)   |

Los puertos del mando siempre reflejan el mando elegido en
`INP_SelectedGamepad`: escribe el número (0-3) y luego lee los controles.
Escribir un número fuera de 0-3 se ignora. Las teclas indicadas son las
predeterminadas del emulador de escritorio (las flechas para la cruceta; se pueden
reconfigurar).

**Lo que devuelve una lectura** no es solo 0 o 1. Cada dirección y botón
informa de un número de fotogramas con signo, recortado a +/-3600:

  * **mayor que 0**: pulsado, durante ese número de fotogramas (1 = el fotograma en que se
    pulsó);
  * **0 o menos**: no pulsado, durante ese número de fotogramas (-1 = el fotograma en que se
    soltó; un mando que nunca se ha tocado lee -3600).

Así que comprueba si está *pulsado* con `IGT R0, 0`, y detecta una pulsación nueva con `IEQ
R0, 1`. `INP_GamepadConnected` es un simple 0/1. La cruceta no puede informar de
Left y Right (ni de Up y Down) pulsados a la vez: pulsar uno suelta
el opuesto. La entrada del anfitrión se captura una vez por fotograma, al empezar este:
lo que lees no cambia durante un fotograma. Un mando que no está
conectado (consulta `INP_GamepadConnected`) ignora la entrada y sigue leyendo
-3600.

```
    out   INP_SelectedGamepad, 0
    in    R0, INP_GamepadButtonA
    igt   R0, 0                     ; R0 = 1 mientras A está pulsado
    jf    R0, _not_pressed
```

## CARTRIDGE

| Modo | Puerto  | Nombre                 | Descripción                             |
| ---- | ------- | ---------------------- | --------------------------------------- |
| `R`  | `0x500` | `CAR_Connected`        | estado de conexión del cartucho         |
| `R`  | `0x501` | `CAR_ProgramROMSize`   | obtiene el tamaño de la ROM del programa |
| `R`  | `0x502` | `CAR_NumberOfTextures` | obtiene el número de texturas del cartucho |
| `R`  | `0x503` | `CAR_NumberOfSounds`   | obtiene el número de sonidos del cartucho |

## MEMCARD

| Modo  | Puerto  | Nombre          | Descripción                                 |
| ----- | ------- | --------------- | ------------------------------------------- |
| `R`   | `0x600` | `MEM_Connected` | estado de conexión de la tarjeta de memoria |

El contenido de la tarjeta no se lee a través de un puerto: aparece en memoria en
`0x30000000` (256k palabras, consulta el [Mapa de memoria](#mapa-de-memoria-de-vircon32)) y
se copia con `MOV` normales o con [MOVS](#movs). Comprueba primero `MEM_Connected`.
Las escrituras persisten: los emuladores guardan la tarjeta al final de cada fotograma.
Por convención de la biblioteca oficial, las primeras 20 palabras de la tarjeta son una
**firma** del juego (todo ceros significa una tarjeta vacía); un programa debería comprobarla
antes de fiarse de los datos y escribir la suya propia al formatear. Consulta
[Archivo de tarjeta de memoria](#archivo-de-tarjeta-de-memoria) para ver el formato en disco.

# Instrucciones de Vircon32

## HLT

Detiene la CPU

### Descripción

HLT activa el indicador Halt de la CPU. Esto hace que la CPU deje de ejecutar
hasta que el indicador se desactive en el siguiente encendido o reinicio de la consola.

Ten en cuenta que los demás componentes siguen funcionando: por ejemplo, si la
SPU estaba reproduciendo música, lo seguirá haciendo.

### Variantes y acciones

| Forma | Acción de procesamiento |
| ----- | ----------------------- |
| `HLT` | `HaltFlag = 1;`         |

## WAIT

Pausa la ejecución hasta que empiece el siguiente fotograma

### Descripción

`WAIT` activa el indicador Wait de la CPU. Esto hace que la CPU pause la
ejecución hasta que el indicador se desactive cuando el temporizador señale el inicio del
siguiente fotograma. Las acciones de reinicio o encendido también reanudan la ejecución de la CPU,
ya que también hacen que empiece un fotograma nuevo.

Cuando empieza el nuevo fotograma, la CPU reanuda la ejecución siguiendo el
orden habitual, es decir, procesando la instrucción que va justo después de WAIT. Ten en cuenta
que los demás componentes siguen funcionando.

### Variantes y acciones

| Forma  | Acción de procesamiento |
| ------ | ----------------------- |
| `WAIT` | `WaitFlag = 1;`         |

## JMP

Salto incondicional.

### Descripción

`JMP` realiza un salto incondicional a la dirección indicada por
su operando. Tras procesar esta instrucción, la CPU continúa la
ejecución en la nueva dirección.

Esto provoca una redirección forzosa del flujo del programa a la dirección indicada;
se consigue modificando el registro interno **InstructionPointer**.
La dirección está en algún otro punto de la lógica del programa, normalmente
identificada por alguna etiqueta.

### Variantes y acciones

| Forma           | Acción de procesamiento           |
| --------------- | --------------------------------- |
| `JMP Immediate` | `InstructionPointer = Immediate;` |
| `JMP DSTREG`    | `InstructionPointer = DSTREG;`    |

El destino es una dirección absoluta, así que `JMP _label` funciona en cualquier punto del
programa. `JMP Rn` permite saltos calculados (tablas de saltos: carga la dirección de la
etiqueta del caso desde una tabla de entradas `pointer`).

## CALL

Llama a una subrutina

### Descripción

CALL realiza una llamada a una subrutina en la dirección indicada. Al procesar
esta instrucción, el Instruction Pointer actual (que ya se había
incrementado) se guarda en la cima de la pila y luego se
sobrescribe con la nueva dirección. La ejecución continúa en la nueva
dirección.

### Variantes y acciones

| Forma            | Acción de procesamiento                                           |
| ---------------- | ----------------------------------------------------------------- |
| `CALL Immediate` | `Stack.Push(InstructionPointer); InstructionPointer = Immediate;` |
| `CALL DSTREG`    | `Stack.Push(InstructionPointer); InstructionPointer = DSTREG;`    |

## RET

Vuelve de una subrutina

### Descripción

`RET` vuelve de una subrutina llamada previamente. Al procesar esta
instrucción, el Instruction Pointer actual se sobrescribe con el
valor de la cima de la pila. La ejecución continúa entonces en esa
dirección guardada previamente.

### Variantes y acciones

| Forma | Acción de procesamiento              |
| ----- | ------------------------------------ |
| `RET` | `InstructionPointer  = Stack.Pop();` |

## JT

Salta si es verdadero (*Jump if True*): un salto condicional que se usa normalmente tras una
instrucción de comparación; si el registro consultado contiene un valor verdadero (1), salta
a la dirección indicada.

### Descripción

`JT` realiza un salto solo si su primer operando es verdadero, es decir, distinto de cero
tomado como entero. En ese caso se comporta igual que un
salto incondicional. En caso contrario no tiene ningún efecto.

### NOTA

A efectos de comparaciones y saltos condicionales en Vircon32:

  * verdadero es 1 (técnicamente, distinto de cero)
  * falso es 0

### Variantes y acciones

| Forma                   | Acción de procesamiento                            |
| ----------------------- | -------------------------------------------------- |
| `JT  DSTREG, Immediate` | `if (DSTREG != 0) InstructionPointer = Immediate;` |
| `JT  DSTREG, SRCREG`    | `if (DSTREG != 0) InstructionPointer = SRCREG;`    |

## JF

Salta si es falso (*Jump if False*): un salto condicional que se usa normalmente tras una
instrucción de comparación; si el registro consultado contiene un valor falso (0), salta
a la dirección indicada.

### Descripción

`JF` realiza un salto solo si su primer operando es falso, es decir, cero
tomado como entero. En ese caso se comporta igual que un
salto incondicional. En caso contrario no tiene ningún efecto.

### NOTA

A efectos de comparaciones y saltos condicionales en Vircon32:

  * verdadero es 1 (técnicamente, distinto de cero)
  * falso es 0

### Variantes y acciones

| Forma                   | Acción de procesamiento                            |
| ----------------------- | -------------------------------------------------- |
| `JF  DSTREG, Immediate` | `if (DSTREG == 0) InstructionPointer = Immediate;` |
| `JF  DSTREG, SRCREG`    | `if (DSTREG == 0) InstructionPointer = SRCREG;`    |

## Comparaciones

A efectos de comparaciones y saltos condicionales en Vircon32:

  * verdadero es 1 (técnicamente, distinto de cero)
  * falso es 0

No hay registro de indicadores. Una comparación escribe su resultado 1 o 0 en su
**primer operando registro** (destruyendo ese operando: cópialo antes si aún
lo necesitas), y un [JT](#jt) o [JF](#jf) posterior comprueba ese registro:

```
    mov   R1, R0                ; conserva R0
    ilt   R1, 10                ; R1 = (R0 < 10)
    jt    R1, _small
```

Hay seis operaciones relacionales (para enteros y flotantes):

  * (xEQ) es igual a
  * (xNE) es distinto de
  * (xLT) es menor que
  * (xLE) es menor o igual que
  * (xGT) es mayor que
  * (xGE) es mayor o igual que

## IEQ

Comparación de igualdad entera

### Descripción

IEQ recibe dos operandos interpretados como enteros y comprueba si son
iguales. Guarda el resultado booleano en el primer operando, que
siempre es un registro.

### Variantes y acciones

| Forma                   | Acción de procesamiento                   |
| ----------------------- | ----------------------------------------- |
| `IEQ DSTREG, Immediate` | `DSTREG = (DSTREG == Immediate) ? 1 : 0;` |
| `IEQ DSTREG, SRCREG`    | `DSTREG = (DSTREG == SRCREG)    ? 1 : 0;` |

## INE

Entero distinto

### Descripción

INE recibe dos operandos interpretados como enteros y comprueba si son
diferentes. Guarda el resultado booleano en el primer operando, que
siempre es un registro.

### Variantes y acciones

| Forma                   | Acción de procesamiento                   |
| ----------------------- | ----------------------------------------- |
| `INE DSTREG, Immediate` | `DSTREG = (DSTREG != Immediate) ? 1 : 0;` |
| `INE DSTREG, SRCREG`    | `DSTREG = (DSTREG != SRCREG)    ? 1 : 0;` |

## IGT

Entero mayor que

### Descripción

IGT recibe dos operandos interpretados como enteros y comprueba si el primero
es mayor que el segundo. Guarda el resultado booleano en el
primer operando, que siempre es un registro.

### Variantes y acciones

| Forma                   | Acción de procesamiento                   |
| ----------------------- | ----------------------------------------- |
| `IGT DSTREG, Immediate` | `DSTREG = (DSTREG >  Immediate) ? 1 : 0;` |
| `IGT DSTREG, SRCREG`    | `DSTREG = (DSTREG >  SRCREG)    ? 1 : 0;` |

## IGE

Entero mayor o igual que

### Descripción

IGE recibe dos operandos interpretados como enteros y comprueba si el primero
es mayor o igual que el segundo. Guarda el resultado booleano
en el primer operando, que siempre es un registro.

### Variantes y acciones

| Forma                   | Acción de procesamiento                   |
| ----------------------- | ----------------------------------------- |
| `IGE DSTREG, Immediate` | `DSTREG = (DSTREG >= Immediate) ? 1 : 0;` |
| `IGE DSTREG, SRCREG`    | `DSTREG = (DSTREG >= SRCREG)    ? 1 : 0;` |

## ILT

Entero menor que

### Descripción

ILT recibe dos operandos interpretados como enteros y comprueba si el primero
es menor que el segundo. Guarda el resultado booleano en el
primer operando, que siempre es un registro.

### Variantes y acciones

| Forma                   | Acción de procesamiento                   |
| ----------------------- | ----------------------------------------- |
| `ILT DSTREG, Immediate` | `DSTREG = (DSTREG <  Immediate) ? 1 : 0;` |
| `ILT DSTREG, SRCREG`    | `DSTREG = (DSTREG <  SRCREG)    ? 1 : 0;` |

## ILE

Entero menor o igual que

### Descripción

ILE recibe dos operandos interpretados como enteros y comprueba si el primero
es menor o igual que el segundo. Guarda el resultado booleano en
el primer operando, que siempre es un registro.

### Variantes y acciones

| Forma                   | Acción de procesamiento                   |
| ----------------------- | ----------------------------------------- |
| `ILE DSTREG, Immediate` | `DSTREG = (DSTREG <= Immediate) ? 1 : 0;` |
| `ILE DSTREG, SRCREG`    | `DSTREG = (DSTREG <= SRCREG)    ? 1 : 0;` |

## FEQ

Comparación de igualdad flotante

### Descripción

FEQ recibe dos operandos interpretados como flotantes y comprueba si son
iguales. Guarda el resultado booleano en el primer operando, que
siempre es un registro.

### Variantes y acciones

| Forma                   | Acción de procesamiento                   |
| ----------------------- | ----------------------------------------- |
| `FEQ DSTREG, Immediate` | `DSTREG = (DSTREG == Immediate) ? 1 : 0;` |
| `FEQ DSTREG, SRCREG`    | `DSTREG = (DSTREG == SRCREG)    ? 1 : 0;` |

## FNE

Flotante distinto

### Descripción

FNE recibe dos operandos interpretados como flotantes y comprueba si son
diferentes. Guarda el resultado booleano en el primer operando, que
siempre es un registro.

### Variantes y acciones

| Forma                   | Acción de procesamiento                   |
| ----------------------- | ----------------------------------------- |
| `FNE DSTREG, Immediate` | `DSTREG = (DSTREG != Immediate) ? 1 : 0;` |
| `FNE DSTREG, SRCREG`    | `DSTREG = (DSTREG != SRCREG)    ? 1 : 0;` |

## FGT

Flotante mayor que

### Descripción

FGT recibe dos operandos interpretados como flotantes y comprueba si el primero
es mayor que el segundo. Guarda el resultado booleano en el primer
operando, que siempre es un registro.

### Variantes y acciones

| Forma                   | Acción de procesamiento                   |
| ----------------------- | ----------------------------------------- |
| `FGT DSTREG, Immediate` | `DSTREG = (DSTREG >  Immediate) ? 1 : 0;` |
| `FGT DSTREG, SRCREG`    | `DSTREG = (DSTREG >  SRCREG)    ? 1 : 0;` |

## FGE

Flotante mayor o igual que

### Descripción

FGE recibe dos operandos interpretados como flotantes y comprueba si el primero
es mayor o igual que el segundo. Guarda el resultado booleano
en el primer operando, que siempre es un registro.

### Variantes y acciones

| Forma                   | Acción de procesamiento                   |
| ----------------------- | ----------------------------------------- |
| `FGE DSTREG, Immediate` | `DSTREG = (DSTREG >= Immediate) ? 1 : 0;` |
| `FGE DSTREG, SRCREG`    | `DSTREG = (DSTREG >= SRCREG)    ? 1 : 0;` |

## FLT

Flotante menor que

### Descripción

FLT recibe dos operandos interpretados como flotantes y comprueba si el primero
es menor que el segundo. Guarda el resultado booleano en el primer
operando, que siempre es un registro.

### Variantes y acciones

| Forma                   | Acción de procesamiento                   |
| ----------------------- | ----------------------------------------- |
| `FLT DSTREG, Immediate` | `DSTREG = (DSTREG <  Immediate) ? 1 : 0;` |
| `FLT DSTREG, SRCREG`    | `DSTREG = (DSTREG <  SRCREG)    ? 1 : 0;` |

## FLE

Flotante menor o igual que

### Descripción

FLE recibe dos operandos interpretados como flotantes y comprueba si el primero
es menor o igual que el segundo. Guarda el resultado booleano en el
primer operando, que siempre es un registro.

### Variantes y acciones

| Forma                   | Acción de procesamiento                   |
| ----------------------- | ----------------------------------------- |
| `FLE DSTREG, Immediate` | `DSTREG = (DSTREG <= Immediate) ? 1 : 0;` |
| `FLE DSTREG, SRCREG`    | `DSTREG = (DSTREG <= SRCREG)    ? 1 : 0;` |

## MOV

MOVE: instrucción de propósito general para copiar datos.

El acceso indirecto se consigue con los **`[  ]`** (corchetes)
que rodean el valor que queremos desreferenciar (no nos interesa
la cosa directa, la dirección de memoria, sino indirectamente
lo que contiene esa dirección de memoria).

### Descripción

MOV copia el valor indicado en su segundo operando (origen) en el
registro o la dirección de memoria indicados por su primer operando (destino).
MOV es la instrucción más compleja de procesar porque tiene que
distinguir entre 8 modos de direccionamiento diferentes.

La instrucción indica cuál de los 8 modos usar en su
campo “Addressing mode”, cuyos valores posibles se interpretan de la
siguiente manera:

### Variantes y acciones

| Tipo                | Binario | Forma                      | Acción de procesamiento     |
| ------------------- | ------ | -------------------------- | --------------------------- |
| `RegFromImm`        | `000`  | `MOV DSTREG, Imm`          | `DSTREG = Imm;`             |
| `RegFromReg`        | `001`  | `MOV DSTREG, SRCREG`       | `DSTREG = SRCREG;`          |
| `RegFromImmAddr`    | `010`  | `MOV DSTREG, [Imm]`        | `DSTREG = MEM[Imm];`        |
| `RegFromRegAddr`    | `011`  | `MOV DSTREG, [SRCREG]`     | `DSTREG = MEM[SRCREG];`     |
| `RegFromAddrOffset` | `100`  | `MOV DSTREG, [SRCREG+Imm]` | `DSTREG = MEM[SRCREG+Imm];` |
| `ImmAddrFromReg`    | `101`  | `MOV [Imm], SRCREG`        | `MEM[Imm] = SRCREG;`        |
| `RegAddrFromReg`    | `110`  | `MOV [DSTREG], SRCREG`     | `MEM[DSTREG] = SRCREG;`     |
| `AddrOffsetFromReg` | `111`  | `MOV [DSTREG+Imm], SRCREG` | `MEM[DSTREG+Imm] = SRCREG;` |

MOV no puede mover de memoria a memoria (usa [MOVS](#movs)), no puede guardar un
inmediato en memoria (cárgalo antes en un registro), y el desplazamiento de un `[SRCREG+Imm]`
debe ser un entero sin más, no una etiqueta. Una etiqueta usada como `Imm`
carga su dirección. Ninguno de los operandos puede ser un IOPort (usa [IN](#in) /
[OUT](#out)).

| CLAVE      | Descripción                                   |
| ---------- | --------------------------------------------- |
| Imm        | valor inmediato (Immediate Value): `0xAF`     |
| Reg        | registro (Register): `R7`                     |
| ImmAddr    | dirección inmediata (ImmediateAddress): `[0x00004FFF]` |
| RegAddr    | dirección en registro (RegisterAddress): `[R3]` |
| AddrOffset | dirección con desplazamiento (AddressOffset): `[R1+73]` |
| `MEM[]`    | acceso a memoria (una palabra de 32 bits)     |
| `DSTREG`   | registro de destino (primer operando)         |
| `SRCREG`   | registro de origen (segundo operando)         |

## LEA

Carga la dirección efectiva de una posición de memoria.

### Descripción

LEA recibe una dirección de memoria como segundo operando. Guarda esa dirección (no
su contenido) en el registro dado como primer operando. El caso más útil
es cuando la dirección se da en la forma puntero + desplazamiento, ya que la
suma se realiza automáticamente. No toca la memoria, así que es
equivalente a una copia de registro (`LEA R1, [R2]`) o a una suma (`LEA R1, [R2+5]`)
sin alterar `R2`; el uso típico es obtener la dirección de una variable local de la pila:
`LEA R0, [BP-3]`.

### Variantes y acciones

| Forma                            | Acción de procesamiento        |
| -------------------------------- | ------------------------------ |
| `LEA DSTREG, [SRCREG]`           | `DSTREG = SRCREG;`             |
| `LEA DSTREG, [SRCREG+Immediate]` | `DSTREG = SRCREG + Immediate;` |

## PUSH

Guarda el contenido de un registro en la cima de la pila

### Descripción

PUSH usa la pila hardware de la CPU para añadir el valor contenido en el
registro dado a la cima de la pila. Cuando apilas un valor con PUSH,
el PUNTERO DE PILA (SP) se ajusta hacia abajo en una posición de dirección (la pila
crece hacia abajo).

### Variantes y acciones

| Forma         | Acción de procesamiento |
| ------------- | ----------------------- |
| `PUSH DSTREG` | `Stack.Push(DSTREG);`   |

## POP

Carga en un registro desde la cima de la pila

### Descripción

POP usa la pila hardware de la CPU para retirar un valor de la cima de la
pila y escribirlo en el registro dado. Cuando desapilas un valor con POP,
el PUNTERO DE PILA (SP) se ajusta hacia arriba en una posición de dirección
(la pila crece hacia abajo y decrece hacia arriba).

### Variantes y acciones

| Forma        | Acción de procesamiento |
| ------------ | ----------------------- |
| `POP DSTREG` | `DSTREG = Stack.Pop();` |

## IN

Lee de un puerto de E/S

### Descripción

IN usa el bus de control para leer de un puerto de E/S de otro chip y
guarda el valor devuelto en el registro indicado. Esta petición de lectura
puede tener efectos secundarios según el puerto indicado.

### Variantes y acciones

| Forma                   | Acción de procesamiento      |
| ----------------------- | ---------------------------- |
| `IN DSTREG, PortNumber` | `DSTREG = Port[PortNumber];` |

`PortNumber` es una constante (los nombres de puerto de [IOPorts](#ioports), o un
número de hasta 14 bits): no puede venir de un registro, así que el puerto queda fijado
en el programa. Leer un puerto de solo escritura provoca `InvalidPortRead`.

## OUT

Escribe en un puerto de E/S

### Descripción

OUT usa el bus de control para escribir el valor indicado en un puerto de E/S de
otro chip. Esta petición de escritura puede tener efectos secundarios según
el puerto indicado.

### Variantes y acciones

| Forma                       | Acción de procesamiento         |
| --------------------------- | ------------------------------- |
| `OUT PortNumber, Immediate` | `Port[PortNumber] = Immediate;` |
| `OUT PortNumber, SRCREG`    | `Port[PortNumber] = SRCREG;`    |

Escribir en un puerto de solo lectura provoca `InvalidPortWrite`. Los puertos que contienen flotantes
(`GPU_DrawingScaleX/Y`, `GPU_DrawingAngle`, los puertos de volumen y velocidad de la SPU)
reciben el **patrón de bits** del flotante: `OUT GPU_DrawingAngle, 0.5` es válido al
ensamblarse, ya que el ensamblador convierte el literal en sus bits de flotante.

## MOVS

Copia una cadena (memcpy por hardware)

### Descripción

MOVS copia un valor desde la dirección de memoria a la que apunta SR a la
que apunta DR (como en un hipotético MOV [DR], [SR]). Luego implementa un
bucle local que se repite hasta que el contador de CR llega a 0, mientras
trabaja sobre direcciones consecutivas.

Ten en cuenta que, incluso cuando se llama con un valor de CR igual a cero o menor, MOVS
siempre copia al menos una palabra. CR se descuenta hasta cero y nunca baja
de ahí.

Esta instrucción es la única forma en la CPU de Vircon32 de copiar valores directamente
entre 2 posiciones de memoria sin pasar por un registro.

### Variantes y acciones

| Forma  | Acción de procesamiento              |
| ------ | ------------------------------------ |
| `MOVS` | ver más abajo                        |

### Acciones de procesamiento

El hardware procesa una palabra por ciclo (volviendo a ejecutar la instrucción); el
bucle de abajo es el efecto neto.

```
do
{
    MEM[DR]  = MEM[SR];
    DR       = DR + 1; // DR: registro de destino (R13)
    SR       = SR + 1; // SR: registro de origen (R12)
    if (CR > 0)
    {
        CR   = CR - 1; // CR: registro contador (R11), nunca por debajo de 0
    }
} while (CR > 0);
```

## SETS

Rellena una cadena (memset por hardware)

### Descripción

SETS copia el valor de SR en la dirección a la que apunta DR (como en un MOV
[DR], SR). Luego implementa un bucle local que se repite hasta que el
contador de CR llega a 0, mientras escribe en direcciones consecutivas.

Ten en cuenta que, incluso cuando se llama con un valor de CR igual a cero o menor, SETS
siempre guarda al menos una palabra. CR se descuenta hasta cero y nunca baja
de ahí.

### Variantes y acciones

| Forma  | Acción de procesamiento          |
| ------ | -------------------------------- |
| `SETS` | ver más abajo                    |

### Acciones de procesamiento

```
do
{
    Memory[DR]  = SR;     // SR: registro de origen (R12)
    DR          = DR + 1; // DR: registro de destino (R13)
    if (CR > 0)
    {
        CR      = CR - 1; // CR: registro contador (R11), nunca por debajo de 0
    }
} while (CR > 0);
```

## CMPS

Compara cadenas (memcmp por hardware)

### Descripción

CMPS compara el valor de la dirección a la que apunta
DR con el de la dirección a la que apunta SR, restándolos (`[DR] - [SR]`). Luego
implementa un bucle local que se repite hasta que el contador de CR llega a
0 o se encuentra una diferencia, mientras lee direcciones consecutivas. El
resultado de la comparación se guarda en el registro indicado: cero cuando todas
las palabras comparadas eran iguales, positivo cuando la primera palabra distinta en [DR]
era mayor, y negativo cuando la de [SR] era mayor. Las palabras se
comparan como enteros (el resultado es una simple resta, que puede desbordarse
con valores de signo muy diferente).

Ten en cuenta que, incluso cuando se llama con un valor de CR igual a cero o menor, CMPS
siempre compara al menos una palabra. CR se descuenta hasta cero y nunca baja
de ahí. Cuando se encuentra una diferencia, la comparación se detiene antes: DR, SR y
CR siguen refiriéndose entonces a la palabra distinta.

### Variantes y acciones

| Forma         | Acción de procesamiento |
| ------------- | ----------------------- |
| `CMPS DSTREG` | ver más abajo           |

### Acciones de procesamiento

```
do
{
    DSTREG      = Memory[DR] - Memory[SR];
    if (DSTREG != 0)
    {
        break;
    }
    DR          = DR + 1; // DR: registro de destino (R13)
    SR          = SR + 1; // SR: registro de origen (R12)
    if (CR > 0)
    {
        CR      = CR - 1; // CR: registro contador (R11), nunca por debajo de 0
    }
} while (CR > 0);
```

## CIF

Convierte un entero en flotante

### Descripción

CIF interpreta el registro indicado como un valor entero. Luego convierte
ese valor a una representación flotante y guarda el resultado de nuevo en el
mismo registro.

Ten en cuenta que, debido a la precisión limitada de la representación flotante, los valores
suficientemente altos de un entero de 32 bits perderán precisión al
representarse como flotante.

### Variantes y acciones

| Forma        | Acción de procesamiento    |
| ------------ | -------------------------- |
| `CIF DSTREG` | `DSTREG = (float) DSTREG;` |

## CFI

Convierte un flotante en entero

### Descripción

CFI interpreta el registro indicado como un valor flotante. Luego convierte
ese valor a una representación entera y guarda el resultado de nuevo en el
mismo registro. La conversión no se hace redondeando, sino
truncando (se descarta la parte fraccionaria).

Ten en cuenta que, debido al rango mucho mayor de la representación flotante,
los valores flotantes suficientemente altos no caben en un entero de 32 bits: mantén
los valores dentro del rango de los enteros.

### Variantes y acciones

| Forma        | Acción de procesamiento  |
| ------------ | ------------------------ |
| `CFI DSTREG` | `DSTREG = (int) DSTREG;` |

## CIB

Convierte un entero en booleano

### Descripción

CIB interpreta el registro indicado como un valor entero. Luego convierte
ese valor a su representación booleana estándar y guarda el resultado
de nuevo en el mismo registro. Esto significa que todos los valores distintos de cero se
convierten en 1.

### Variantes y acciones

| Forma        | Acción de procesamiento           |
| ------------ | --------------------------------- |
| `CIB DSTREG` | `DSTREG = (DSTREG != 0) ? 1 : 0;` |

## CFB

Convierte un flotante en booleano

### Descripción

CFB interpreta el registro indicado como un valor flotante. Luego convierte
ese valor en 0 (para el valor flotante 0.0) o en 1 (para cualquier otro valor)
y lo guarda de nuevo en ese registro.

### Variantes y acciones

| Forma        | Acción de procesamiento             |
| ------------ | ----------------------------------- |
| `CFB DSTREG` | `DSTREG = (DSTREG != 0.0) ? 1 : 0;` |

## NOT

NOT a nivel de bits

### Descripción

NOT realiza un ‘not’ binario invirtiendo todos los bits del
registro indicado.

### Variantes y acciones

| Forma        | Acción de procesamiento |
| ------------ | ----------------------- |
| `NOT DSTREG` | `DSTREG = ~DSTREG;`     |

## AND

AND a nivel de bits

### Descripción

AND realiza un **AND a nivel de bits** entre cada par de bits correspondientes de
los 2 operandos indicados. El resultado se guarda en el primero de ellos,
que siempre es un registro.

### Tabla de verdad de AND

| A     | B     | X     |
| ----- | ----- | ----- |
| falso | falso | falso |
| falso | verdadero | falso |
| verdadero | falso | falso |
| verdadero | verdadero | verdadero |

### Variantes y acciones

| Forma                   | Acción de procesamiento        |
| ----------------------- | ------------------------------ |
| `AND DSTREG, Immediate` | `DSTREG = DSTREG & Immediate;` |
| `AND DSTREG, SRCREG`    | `DSTREG = DSTREG & SRCREG;`    |

## OR

OR inclusivo a nivel de bits (iOR)

### Descripción

OR realiza un **OR INCLUSIVO a nivel de bits** entre cada par de bits
correspondientes de los 2 operandos indicados. El resultado se guarda en el primero de
ellos, que siempre es un registro.

### Tabla de verdad de iOR

| A     | B     | X     |
| ----- | ----- | ----- |
| falso | falso | falso |
| falso | verdadero | verdadero |
| verdadero | falso | verdadero |
| verdadero | verdadero | verdadero |

### Variantes y acciones

| Forma                  | Acción de procesamiento         |
| ---------------------- | ------------------------------- |
| `OR DSTREG, Immediate` | `DSTREG = DSTREG \| Immediate;` |
| `OR DSTREG, SRCREG`    | `DSTREG = DSTREG \| SRCREG;`    |

## XOR

OR exclusivo a nivel de bits (XOR)

### Descripción

XOR realiza un **OR EXCLUSIVO a nivel de bits** entre cada par de bits
correspondientes de los 2 operandos indicados. El resultado se guarda en el primero de
ellos, que siempre es un registro.

### Tabla de verdad de XOR

| A     | B     | X     |
| ----- | ----- | ----- |
| falso | falso | falso |
| falso | verdadero | verdadero |
| verdadero | falso | verdadero |
| verdadero | verdadero | falso |

### Variantes y acciones

| Forma                   | Acción de procesamiento        |
| ----------------------- | ------------------------------ |
| `XOR DSTREG, Immediate` | `DSTREG = DSTREG ^ Immediate;` |
| `XOR DSTREG, SRCREG`    | `DSTREG = DSTREG ^ SRCREG;`    |

## BNOT

NOT booleano

### Descripción

BNOT interpreta el registro indicado como un booleano y luego lo convierte
en el valor booleano opuesto. Equivale a usar primero CIB y
luego invertir el bit número 0.

### Variantes y acciones

| Forma         | Acción de procesamiento           |
| ------------- | --------------------------------- |
| `BNOT DSTREG` | `DSTREG = (DSTREG == 0) ? 1 : 0;` |

### Fe de erratas

Antes de la versión **v25.10.29**, había un error en el compilador por el que, en
algunos contextos, se aplicaba por equivocación un NOT a nivel de bits en lugar de un
NOT booleano. Actualizar a v25.10.29 o posterior corrige este problema.

## SHL

Desplazamiento de bits a la izquierda

### Descripción

SHL realiza un desplazamiento de bits a la izquierda en el registro indicado. El
segundo operando se toma como un número entero de posiciones que desplazar.

Desplazar 0 posiciones no tiene ningún efecto, mientras que los valores negativos producen
un desplazamiento a la derecha.

El tipo de desplazamiento es lógico: en los desplazamientos a la izquierda, el desbordamiento se descarta y
se introducen ceros como bits menos significativos.

En los desplazamientos a la derecha, lo que sale por abajo se descarta y se introducen ceros como bits
más significativos.

### Variantes y acciones

| Forma                   | Acción de procesamiento         |
| ----------------------- | ------------------------------- |
| `SHL DSTREG, Immediate` | `DSTREG = DSTREG << Immediate;` |
| `SHL DSTREG, SRCREG`    | `DSTREG = DSTREG << SRCREG;`    |

### NOTA

El desplazamiento a la derecha es **lógico**: desplazar a la derecha (`SHL` con un valor negativo)
introduce bits 0 por la izquierda, *incluso con valores negativos*. No hay
instrucción de desplazamiento aritmético (que conserve el signo). Para dividir a la mitad un número con signo,
usa [IDIV](#idiv) (trunca hacia cero) o, para conservar el signo, desplaza el
valor absoluto y restaura el signo, como hacen los compiladores:

```
    mov   R1, R0
    ilt   R1, 0                 ; R1 = 1 si es negativo
    imul  R1, -1                ; R1 = todo unos si es negativo, si no 0
    xor   R0, R1                ; (x ^ máscara) ...
    shl   R0, -3                ; desplazamiento lógico del valor invertido
    xor   R0, R1                ; ... ^ máscara: x >> 3 aritmético
```

El emulador de escritorio lo implementa como un desplazamiento de C++ sin signo (`>>=` sobre el
patrón de bits sin signo), y por ese motivo el `>>` con signo de los compiladores se construye con
desplazamientos lógicos. Un número de posiciones de 32 o más queda indefinido en el
lenguaje anfitrión del emulador (en anfitriones x86 el número se toma módulo 32): aplica tú mismo
una máscara al número de posiciones.

Historial: revisiones anteriores de este documento afirmaban que un desplazamiento a la derecha
copia el bit de signo. Era incorrecto: el código fuente del emulador muestra un desplazamiento
lógico.

## IADD

Suma entera

### Descripción

IADD interpreta sus dos operandos como enteros y realiza una
suma. El resultado se guarda en el primer operando, que siempre es un
registro. Los bits de desbordamiento se descartan.

### Variantes y acciones

| Forma                    | Acción de procesamiento       |
| ------------------------ | ----------------------------- |
| `IADD DSTREG, Immediate` | `DSTREG = DSTREG + Immediate` |
| `IADD DSTREG, SRCREG`    | `DSTREG = DSTREG + SRCREG`    |

## ISUB

Resta entera

### Descripción

ISUB interpreta sus dos operandos como enteros y realiza una
resta. El resultado se guarda en el primer operando, que siempre es un
registro. Los bits de desbordamiento se descartan.

### Variantes y acciones

| Forma                    | Acción de procesamiento       |
| ------------------------ | ----------------------------- |
| `ISUB DSTREG, Immediate` | `DSTREG = DSTREG - Immediate` |
| `ISUB DSTREG, SRCREG`    | `DSTREG = DSTREG - SRCREG`    |

## IMUL

Multiplicación entera

### Descripción

IMUL interpreta sus dos operandos como enteros y realiza una
multiplicación. El resultado se guarda en el primer operando, que
siempre es un registro. Los bits de desbordamiento se descartan.

### Variantes y acciones

| Forma                    | Acción de procesamiento       |
| ------------------------ | ----------------------------- |
| `IMUL DSTREG, Immediate` | `DSTREG = DSTREG * Immediate` |
| `IMUL DSTREG, SRCREG`    | `DSTREG = DSTREG * SRCREG`    |

## IDIV

División entera

### Descripción

IDIV interpreta sus dos operandos como enteros y realiza una división.
El resultado (cociente) se guarda en el primer operando, que siempre es un
registro. El cociente se trunca hacia cero (como en C). Un divisor igual a cero
provoca `DivisionError`. (`-2147483648 / -1` se desborda; ahí el emulador realiza una
división `int32` del anfitrión, que provoca una excepción en algunos anfitriones. Evítalo; lo mismo
se aplica a `IMOD`).

### Variantes y acciones

| Forma                    | Acción de procesamiento       |
| ------------------------ | ----------------------------- |
| `IDIV DSTREG, Immediate` | `DSTREG = DSTREG / Immediate` |
| `IDIV DSTREG, SRCREG`    | `DSTREG = DSTREG / SRCREG`    |

## IMOD

Módulo entero

### Descripción

IMOD interpreta sus dos operandos como enteros y realiza una división.
El resto de esa división se guarda en el primer operando, que
siempre es un registro. El resto tiene el signo del dividendo (como en C), así que
el `IMOD` de un número negativo es negativo o cero: usa antes [IABS](#iabs) o vuelve a sumar
el módulo para obtener un módulo matemático auténtico. Un divisor igual a cero provoca
`DivisionError`.

### Variantes y acciones

| Forma                    | Acción de procesamiento       |
| ------------------------ | ----------------------------- |
| `IMOD DSTREG, Immediate` | `DSTREG = DSTREG % Immediate` |
| `IMOD DSTREG, SRCREG`    | `DSTREG = DSTREG % SRCREG`    |

## ISGN

Cambio de signo entero

### Descripción

ISGN interpreta el registro operando como un entero e invierte su signo.

### Variantes y acciones

| Forma         | Acción de procesamiento |
| ------------- | ----------------------- |
| `ISGN DSTREG` | `DSTREG = -DSTREG`      |

## IMIN

Mínimo entero

### Descripción

IMIN interpreta sus dos operandos como enteros. Luego toma el
mínimo (el menor) de ambos valores y lo guarda en el primer operando,
que siempre es un registro.

### Variantes y acciones

| Forma                    | Acción de procesamiento           |
| ------------------------ | --------------------------------- |
| `IMIN DSTREG, Immediate` | `DSTREG = min(DSTREG, Immediate)` |
| `IMIN DSTREG, SRCREG`    | `DSTREG = min(DSTREG, SRCREG)`    |

## IMAX

Máximo entero

### Descripción

IMAX interpreta sus dos operandos como enteros. Luego toma el
máximo (el mayor) de ambos valores y lo guarda en el primer operando, que
siempre es un registro.

### Variantes y acciones

| Forma                    | Acción de procesamiento           |
| ------------------------ | --------------------------------- |
| `IMAX DSTREG, Immediate` | `DSTREG = max(DSTREG, Immediate)` |
| `IMAX DSTREG, SRCREG`    | `DSTREG = max(DSTREG, SRCREG)`    |

## IABS

Valor absoluto entero

### Descripción

IABS interpreta el registro operando como un entero y toma su valor absoluto.

### Variantes y acciones

| Forma         | Acción de procesamiento |
| ------------- | ----------------------- |
| `IABS DSTREG` | `DSTREG = abs(DSTREG)`  |

## FADD

Suma flotante

### Descripción

FADD interpreta sus dos operandos como flotantes y realiza una suma.
El resultado se guarda en el primer operando, que siempre es un registro.
Los resultados siguen IEEE-754 de precisión simple.

### Variantes y acciones

| Forma                    | Acción de procesamiento       |
| ------------------------ | ----------------------------- |
| `FADD DSTREG, Immediate` | `DSTREG = DSTREG + Immediate` |
| `FADD DSTREG, SRCREG`    | `DSTREG = DSTREG + SRCREG`    |

## FSUB

Resta flotante

### Descripción

FSUB interpreta sus dos operandos como flotantes y realiza una
resta. El resultado se guarda en el primer operando, que siempre es un
registro. Los resultados siguen IEEE-754 de precisión simple.

### Variantes y acciones

| Forma                    | Acción de procesamiento       |
| ------------------------ | ----------------------------- |
| `FSUB DSTREG, Immediate` | `DSTREG = DSTREG - Immediate` |
| `FSUB DSTREG, SRCREG`    | `DSTREG = DSTREG - SRCREG`    |

## FMUL

Multiplicación flotante

### Descripción

FMUL interpreta sus dos operandos como flotantes y realiza una
multiplicación. El resultado se guarda en el primer operando, que
siempre es un registro. Los resultados siguen IEEE-754 de precisión simple.

### Variantes y acciones

| Forma                    | Acción de procesamiento       |
| ------------------------ | ----------------------------- |
| `FMUL DSTREG, Immediate` | `DSTREG = DSTREG * Immediate` |
| `FMUL DSTREG, SRCREG`    | `DSTREG = DSTREG * SRCREG`    |

## FDIV

División flotante

### Descripción

FDIV interpreta sus dos operandos como flotantes y realiza una división.
El resultado (cociente) se guarda en el primer operando, que siempre es un
registro. Un divisor de 0.0 provoca `DivisionError` (no existe el infinito).

### Variantes y acciones

| Forma                    | Acción de procesamiento       |
| ------------------------ | ----------------------------- |
| `FDIV DSTREG, Immediate` | `DSTREG = DSTREG / Immediate` |
| `FDIV DSTREG, SRCREG`    | `DSTREG = DSTREG / SRCREG`    |

## FMOD

Módulo flotante (resto de la división)

### Descripción

FMOD interpreta sus dos operandos como flotantes y realiza una división
en coma flotante. Luego toma el resto de esa división cuando se descarta la
parte fraccionaria del resultado y lo guarda en el primer
operando, que siempre es un registro. El resultado conserva el signo del dividendo
(como el `fmod` de C); un divisor de 0.0 provoca `DivisionError`.

### Variantes y acciones

| Forma                    | Acción de procesamiento       |
| ------------------------ | ----------------------------- |
| `FMOD DSTREG, Immediate` | `DSTREG = DSTREG % Immediate` |
| `FMOD DSTREG, SRCREG`    | `DSTREG = DSTREG % SRCREG`    |

## FSGN

Cambio de signo flotante

### Descripción

FSGN interpreta el registro operando como un flotante e invierte su signo.

### Variantes y acciones

| Forma         | Acción de procesamiento |
| ------------- | ----------------------- |
| `FSGN DSTREG` | `DSTREG = -DSTREG`      |

## FMIN

Mínimo flotante

### Descripción

FMIN interpreta sus dos operandos como flotantes. Luego toma el mínimo
(el menor) de ambos valores y lo guarda en el primer operando, que
siempre es un registro.

### Variantes y acciones

| Forma                    | Acción de procesamiento           |
| ------------------------ | --------------------------------- |
| `FMIN DSTREG, Immediate` | `DSTREG = min(DSTREG, Immediate)` |
| `FMIN DSTREG, SRCREG`    | `DSTREG = min(DSTREG, SRCREG)`    |

## FMAX

Máximo flotante

### Descripción

FMAX interpreta sus dos operandos como flotantes. Luego toma el máximo
(el mayor) de ambos valores y lo guarda en el primer operando, que
siempre es un registro.

### Variantes y acciones

| Forma                    | Acción de procesamiento           |
| ------------------------ | --------------------------------- |
| `FMAX DSTREG, Immediate` | `DSTREG = max(DSTREG, Immediate)` |
| `FMAX DSTREG, SRCREG`    | `DSTREG = max(DSTREG, SRCREG)`    |

## FABS

Valor absoluto en coma flotante

### Descripción

FABS interpreta el registro operando como un flotante y toma su valor
absoluto.

### Variantes y acciones

| Forma         | Acción de procesamiento |
| ------------- | ----------------------- |
| `FABS DSTREG` | `DSTREG = abs(DSTREG)`  |

## FLR

Redondeo hacia abajo en coma flotante (suelo)

### Descripción

FLR interpreta el registro operando como un flotante y lo redondea hacia abajo a
un valor entero. Ten en cuenta que el resultado no se convierte en un entero,
sino que sigue siendo un flotante.

### Variantes y acciones

| Forma        | Acción de procesamiento  |
| ------------ | ------------------------ |
| `FLR DSTREG` | `DSTREG = floor(DSTREG)` |

## CEIL

Redondeo hacia arriba en coma flotante (techo)

### Descripción

CEIL interpreta el registro operando como un flotante y lo redondea hacia arriba a
un valor entero. Ten en cuenta que el resultado no se convierte en un entero,
sino que sigue siendo un flotante.

### Variantes y acciones

| Forma         | Acción de procesamiento |
| ------------- | ----------------------- |
| `CEIL DSTREG` | `DSTREG = ceil(DSTREG)` |

## ROUND

Redondeo al entero más cercano en coma flotante

### Descripción

ROUND interpreta el registro operando como un flotante y lo redondea al
valor entero más cercano. Ten en cuenta que el resultado no se convierte en un
entero, sino que sigue siendo un flotante.

### Variantes y acciones

| Forma          | Acción de procesamiento  |
| -------------- | ------------------------ |
| `ROUND DSTREG` | `DSTREG = round(DSTREG)` |

## SIN

Calcula el seno

### Descripción

SIN interpreta el registro operando como un flotante y calcula el seno de
ese valor. La función seno interpreta su argumento en radianes.

### Variantes y acciones

| Forma        | Acción de procesamiento |
| ------------ | ----------------------- |
| `SIN DSTREG` | `DSTREG = sin(DSTREG)`  |

## ACOS

Arco coseno

### Descripción

ACOS interpreta el registro operando como un flotante y calcula el arco
coseno de ese valor. El resultado se da en radianes, en el intervalo de 0 a
PI. Un valor fuera de -1.0 a 1.0 provoca `ArcCosineError`.

### Variantes y acciones

| Forma         | Acción de procesamiento  |
| ------------- | ------------------------ |
| `ACOS DSTREG` | `DSTREG = acos(DSTREG);` |

## ATAN2

Arco tangente a partir de x e y

### Descripción

ATAN2 interpreta ambos registros operando como flotantes y calcula el
ángulo de un vector tal que Vx = SRCREG y Vy = DSTREG. El resultado se
guarda en el primer registro operando y se da en radianes, en el
intervalo de -PI a PI. El origen de los ángulos está en (Vx  > 0, Vy = 0)
y los ángulos crecen al girar hacia (Vx = 0, Vy > 0). Fíjate en el orden de los
argumentos: **primero y** (DSTREG), **después x** (SRCREG). `ATAN2` con ambos a cero
provoca `ArcTangent2Error`. No hay `COS`, `TAN` ni `ASIN`: obtenlas a partir de las demás
(`cos(x) = sin(x + PI/2)`, `tan(x) = sin(x) / cos(x)`).

### Variantes y acciones

| Forma                  | Acción de procesamiento           |
| ---------------------- | --------------------------------- |
| `ATAN2 DSTREG, SRCREG` | `DSTREG = atan2(DSTREG, SRCREG);` |

## LOG

Logaritmo natural

### Descripción

LOG interpreta el registro operando como un flotante y calcula el
logaritmo en base e de ese valor. Los valores cero o negativos provocan
`LogarithmError`.

### Variantes y acciones

| Forma        | Acción de procesamiento |
| ------------ | ----------------------- |
| `LOG DSTREG` | `DSTREG = log(DSTREG);` |

## POW

Eleva a una potencia

### Descripción

POW interpreta ambos registros operando como flotantes y calcula el resultado
de elevar el primer operando a la potencia del segundo operando. El
resultado se guarda en el primer registro operando. Una base negativa con un
exponente no entero provoca `PowerError`.

### Variantes y acciones

| Forma                | Acción de procesamiento         |
| -------------------- | ------------------------------- |
| `POW DSTREG, SRCREG` | `DSTREG = pow(DSTREG, SRCREG);` |

## BIOS de Vircon32

La BIOS de Vircon32 se encarga de inicializar el sistema, incluida
la gestión de los errores del sistema.

### Textura de la BIOS

Incluye una textura de la BIOS, a la que se puede acceder desde el programa mediante la
textura **-1**.

![Fuente de la BIOS de V32](images/V32_BIOS_texture.png)

### Fuente de la BIOS

En esa textura de la BIOS hay un juego de caracteres que se usa para mostrar texto
en pantalla. En gran medida reproduce el juego de caracteres ASCII extendido (letras
y símbolos de dibujo), aunque hay algunos caracteres alternativos en
varias posiciones.

Las regiones de los símbolos dentro de la textura de la BIOS son las siguientes:

![Fuente de la BIOS de V32](images/V32_BIOS_font.png)

Estas regiones ya están definidas cuando tu cartucho empieza a ejecutarse.

## Especificaciones binarias de Vircon32

Los formatos binarios de Vircon32 son los siguientes:

### Formato de instrucción

![Formato de instrucción de V32](images/V32_instruction_format.png)

| bits    | descripción                                       |
| ------- | ------------------------------------------------- |
| `31-26` | código de operación (opcode)                      |
| `25`    | indicador de valor inmediato                      |
| `24-21` | registro de destino                               |
| `20-17` | registro de origen                                |
| `16-14` | modo de direccionamiento (solo lo usa `MOV`)      |
| `13-0`  | número de puerto (solo lo usan `IN` y `OUT`)      |

Si el bit de **valor inmediato** está activo, se lee una palabra adicional que se
usa como operando de la instrucción.

Qué campos usa cada instrucción:

| Instrucción            | DSTREG (24-21)  | SRCREG (20-17)  | Modo de direccionamiento | Indicador de inmediato |
| ---------------------- | --------------- | --------------- | ------------ | ------------------- |
| `JMP`, `CALL`          | destino (forma con registro) | -  | -            | destino (forma con inmediato) |
| `JT`, `JF`             | registro comprobado | destino (forma con registro) | - | destino (forma con inmediato) |
| ALU/comparación de dos operandos | registro | registro      | -            | segundo operando    |
| de un operando (`NOT` ...) | registro    | -               | -            | -                   |
| `MOV`                  | ver [MOV](#mov) | ver [MOV](#mov) | 0-7          | cuando se usa `Imm` |
| `IN`                   | registro        | -               | -            | -                   |
| `OUT`                  | -               | registro        | -            | valor (forma con inmediato) |
| `LEA`                  | registro        | registro base   | -            | desplazamiento (si no es cero) |

Toda instrucción ocupa **1 palabra**, o **2 palabras** cuando el indicador de inmediato está activo.
Por ejemplo, `JMP _loop` ocupa 2 palabras (la segunda es la dirección), y `JMP R3` ocupa 1.

### ROM V32 empaquetada

![Cabecera de la ROM de V32](images/V32_ROM_header.png)

Una vez ensamblado en forma de objeto y empaquetado junto con los recursos gráficos o
de audio, tenemos esta ROM final. La estructura general es la siguiente:

![Estructura de la ROM de V32](images/V32_ROM_layout.png)

| palabras | descripción                         |
| -------- | ----------------------------------- |
| 1-2   | "V32-CART"                             |
| 3     | versión de Vircon32                    |
| 4     | revisión de Vircon32                   |
| 5-20  | título del CART (el byte 63 es 0x00)   |
| 21    | versión de la ROM                      |
| 22    | revisión de la ROM                     |
| 23    | número de texturas                     |
| 24    | número de sonidos                      |
| 25    | desplazamiento de la ROM del programa (VBIN) |
| 26    | tamaño de la ROM del programa          |
| 27    | desplazamiento de la ROM de vídeo (VTEX) |
| 28    | tamaño de la ROM de vídeo              |
| 29    | desplazamiento de la ROM de audio (VSND) |
| 30    | tamaño de la ROM de audio              |
| 31-32 | reservado                              |

La firma es `V32-CART` para un cartucho y `V32-BIOS` para una BIOS
(el emulador se niega a cargar uno como el otro). La cabecera ocupa 128 bytes
(32 palabras), y la ROM del programa empieza a continuación en el desplazamiento de byte `0x80`. Los
desplazamientos y tamaños de las palabras 25-30 están en **bytes** desde el inicio del
archivo, así que la primera palabra de la ROM del programa (la firma VBIN) está en
`0x80`, su número de palabras está en `0x88` y el código empieza en `0x8C`. Las
áreas de programa, vídeo (texturas) y audio (sonidos) van una tras otra:
`[header][VBIN program][VTEX textures...][VSND sounds...]`, sin huecos,
y el emulador rechaza un archivo en el que un desplazamiento, un tamaño o el tamaño total del
archivo no coincida exactamente. También impone estos límites:

| elemento                | límite                                                 |
| ----------------------- | ------------------------------------------------------ |
| tamaño del archivo      | un múltiplo de 4 bytes                                 |
| ROM del programa del cartucho | de 1 palabra a 128M palabras                     |
| ROM del programa de la BIOS | de 1 palabra a 1M palabras                         |
| texturas del cartucho   | 0-256, cada una de 1x1 a 1024x1024                     |
| sonidos del cartucho    | 0-1024, cada uno de 1 a 256M muestras, 256M muestras en total |
| BIOS                    | exactamente 1 textura y exactamente 1 sonido (hasta 1M muestras) |
| versión/revisión de Vircon | no debe ser más reciente que la del emulador (1.0)  |

### VBIN ensamblado

Una vez ensamblado el código, tenemos el equivalente en Vircon32 de un archivo
objeto, conocido como archivo **VBIN**. Su cabecera es la siguiente:

![Cabecera VBIN de V32](images/V32_VBIN_header.png)

| palabras | descripción                  |
| -------- | ---------------------------- |
| 1-2   | "V32-VBIN"                      |
| 3     | número de palabras de datos     |

Las palabras del programa siguen a la cabecera de 3 palabras (12 bytes). Fíjate en los
desplazamientos de palabra (y en que una palabra son 4 bytes). Esto te será útil para calcular
desplazamientos al depurar. Un VBIN no tiene información de reubicación: las direcciones
quedan fijadas al ensamblarlo, para la base del cartucho (`0x20000000`) o de la
BIOS (`0x10000000`). Varios archivos objeto necesitan un enlazador (`v32asld` de
[v32as], o [v32cc]).

### Textura VTEX

Los recursos de imagen, una vez procesados, se guardan en el formato VTEX de Vircon32,
que tiene la siguiente cabecera:

![Cabecera VTEX de V32](images/V32_VTEX_header.png)

| palabras | descripción                  |
| -------- | ---------------------------- |
| 1-2   | "V32-VTEX"                      |
| 3     | ancho en píxeles                |
| 4     | alto en píxeles                 |

A continuación van los datos de los píxeles: `width   x  height` palabras, fila a fila
desde el píxel superior izquierdo, cada una un color en el [formato de color de la
GPU](#formato-binario-del-color-de-la-gpu) (`0xAABBGGRR`). Una textura mide como máximo
1024x1024. La GPU guarda cada textura como una imagen completa de 1024x1024: la
imagen cargada ocupa su esquina superior izquierda y los píxeles restantes son
`0x00000000` (negro transparente).

### Sonido VSND

Cada recurso de audio se guarda en el formato VSND de Vircon32:

| palabras | descripción                  |
| -------- | ---------------------------- |
| 1-2   | "V32-VSND"                      |
| 3     | número de muestras              |

(una cabecera de 12 bytes) seguida de ese mismo número de muestras de 32 bits, en el [formato
de muestra de la SPU](#formato-binario-de-la-spu) (estéreo de 16 bits con signo, 44,100 muestras
por segundo). Un cartucho lleva hasta 1024 sonidos, con un máximo de 256M
muestras en total.

### Archivo de tarjeta de memoria

Un archivo de tarjeta de memoria empieza con la firma de 8 bytes `V32-MEMC`, seguida
de las 256k palabras (1MB) de datos de la tarjeta; el archivo debe medir exactamente 8 +
1,048,576 bytes o el emulador lo rechaza. Su contenido aparece en memoria
a partir de `0x30000000`; la firma del archivo no forma parte de los
datos direccionables.

## Trampas y detalles del hardware

Una lista de comprobación de cosas en las que es fácil equivocarse:

  * **Todo es una palabra.** Las direcciones aumentan de 1 en 1 por palabra, no de 4 en 4.
    Los datos `string` usan una palabra entera por carácter; no hay cargas de bytes.
  * **La ROM es de solo lectura.** Los datos que etiquetas con `integer`, `string`, ... residen
    en el cartucho y no se pueden escribir. Las variables van en la RAM
    (`0x00000000`...), y la pila usa la parte alta de la RAM; mantenlas separadas.
  * **Los colores son `0xAABBGGRR`**, no `0xRRGGBBAA`.
  * **Los valores incorrectos escritos en los puertos de la GPU/SPU se recortan o se ignoran sin aviso**, no
    se notifican; un dibujo que "no hace nada" puede deberse a una escritura recortada o ignorada.
  * **Las lecturas de memoria no mapeada se solapan (alias)**: solo los bits 28-29 de la dirección eligen la página.
  * **La `RAM` empieza a cero tras cada reinicio**, pero nada más de tus
    variables se inicializa por ti.
  * **Las comparaciones sobrescriben su primer operando**, y no hay indicadores:
    `ILT R1, 5` seguido de `JT R1, _label`. Copia antes el registro si
    necesitas el original.
  * **El desplazamiento a la derecha es lógico** (`SHL R0, -n`), incluso con números negativos.
  * **`MOVS`/`SETS`/`CMPS` siempre procesan al menos una palabra**; `CR` = 0 no es una
    operación nula.
  * **La división por cero es un error en tiempo de ejecución** tanto entera *como* flotante, y
    `ACOS`, `ATAN2`, `LOG`, `POW` tienen errores de dominio; ninguna devuelve NaN ni infinito.
  * **Los inmediatos de las instrucciones flotantes** se convierten desde decimal (`FADD R0, 1`
    es `+1.0`); los de las instrucciones enteras no. `ATAN2` y `POW`
    no tienen forma con inmediato.
  * **Los ceros a la izquierda** en los números: decimal para el ensamblador oficial, octal para
    [v32as] (salvo con `--standard`).
  * **`PUSH` solo acepta registros**; `MOV` no puede guardar un inmediato en memoria ni
    mover de memoria a memoria; `LEA` no puede recibir una etiqueta.
  * **Un fotograma son 250,000 ciclos.** Usa `WAIT` una vez por fotograma para fijar tu bucle
    principal a 60 FPS; el dibujo de un fotograma está limitado por el [presupuesto
    de píxeles](#presupuesto-de-píxeles-de-la-gpu).
  * **Las lecturas del mando son números de fotogramas**, no booleanos: `IGT R0, 0` para mantenido,
    `IEQ R0, 1` para recién pulsado.
  * **Ningún registro sobrevive a una llamada** en la convención de llamada oficial; consulta
    [Convención de llamada](#convención-de-llamada).
  * **El código automodificable** solo funciona desde la RAM (la ROM del programa es de solo lectura),
    y las herramientas oficiales no ofrecen escrituras en `IR`/`IV`.

---

[presentación general de v32ref](README.es.md) · las series de tutoriales: [v32as](v32as/README.es.md), [v32cc](v32cc/README.es.md), [v32cxx](v32cxx/README.es.md), [v32lua](v32lua/README.es.md), [v32sim](v32sim/README.es.md)
