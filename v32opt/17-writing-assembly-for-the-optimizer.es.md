[English](17-writing-assembly-for-the-optimizer.md) | **Español** | [Français](17-writing-assembly-for-the-optimizer.fr.md)

# 17. Escribir ensamblador para el optimizador

> **Itinerario:** programador con experiencia. Lee primero los [capítulos 12](12-registers-instead-of-memory.es.md), [13](13-inlining-and-loops.es.md) y [16](16-what-compilers-tell-the-optimizer.es.md). Necesitas v32opt, v32as, `packrom` y v32sim; v32cc y v32asld para la última sección.

v32opt se hizo para leer lo que escriben los compiladores. También optimiza ensamblador escrito a mano, pero solo hasta donde es capaz de reconocerlo, y además puede cambiar código que escribiste así a propósito. Este capítulo muestra las dos caras: las formas que buscan las pasadas, lo que las hace rendirse, cómo conservar un trozo de código tal cual y cómo enlazar ensamblador con código compilado.

## Contenido

- [Los programas](#los-programas)
- [La forma de una función](#la-forma-de-una-función)
- [La forma de un bucle](#la-forma-de-un-bucle)
- [Punteros al marco](#punteros-al-marco)
- [Registros a mano](#registros-a-mano)
- [Mantener el código fuera de su alcance](#mantener-el-código-fuera-de-su-alcance)
- [Macros y archivos de inclusión](#macros-y-archivos-de-inclusión)
- [Mezclar con código compilado](#mezclar-con-código-compilado)
- [Resumen](#resumen)

## Los programas

Los programas están en [`examples/ch17-shapes/`](examples/ch17-shapes/), programas de laboratorio para [`lab.sh`](examples/ch14-partner/lab.sh) como en el [capítulo 16](16-what-compilers-tell-the-optimizer.es.md#los-programas). [`variants.sh`](examples/ch17-shapes/variants.sh) escribe las versiones modificadas en `var/`, y [`check.sh`](examples/ch17-shapes/check.sh) compara todos los números de este capítulo con [`expected.txt`](examples/ch17-shapes/expected.txt). Todos los recuentos son de un programa completo: el bucle que rellena 64 palabras, la función que las suma y el código de alrededor.

## La forma de una función

[`shapes.asm`](examples/ch17-shapes/shapes.asm) suma las 64 palabras como lo haría un compilador: una función con un nombre que empieza por `__function_`, un marco, las dos variables locales en él y un bucle que hace la prueba al principio.

```asm
__function_total:
  push BP
  mov BP, SP
  isub SP, 2                    ; [BP-1] i, [BP-2] sum
  mov R0, 0
  mov [BP-1], R0
  mov [BP-2], R0
.sum_start:
  mov R0, [BP-1]
  ilt R0, 64
  jf R0, .sum_end
  mov R0, [BP-2]
  mov R1, 0x2000
  mov R2, [BP-1]
  iadd R1, R2
  mov R1, [R1]
  iadd R0, R1
  mov [BP-2], R0
  mov R0, [BP-1]
  iadd R0, 1
  mov [BP-1], R0
  jmp .sum_start
.sum_end:
  mov R0, [BP-2]
  mov SP, BP
  pop BP
  ret
```

| | ciclos | palabras |
|---|---|---|
| tal como está escrito | 1302 | 66 |
| `-O1` | 1302 | 65 |
| `-O2` | 984 | 54 |
| `-O3` | 651 | 80 |

En `-O3`, `-t` cuenta 32 cambios, entre ellos nueve de `promote-regs` (las dos variables locales viven ahora en registros), `loop-invert`, `loop-index` y `loop-unroll-partial`.

Cambia el nombre de la función a `_total` (`var/nofn.asm`) y casi todo eso desaparece:

| | `-O2` | `-O3` |
|---|---|---|
| `__function_total` | 984 ciclos | 651 ciclos |
| `_total` | 1302 ciclos | 1174 ciclos |

Las pasadas que trabajan sobre una función entera (promoción, eliminación del puntero de marco, expansión en línea, `dce`) consideran que una función es lo que empieza en una etiqueta `__function_`. El código bajo cualquier otra etiqueta sigue recibiendo las pasadas de mirilla y algunas pasadas de bucle: aquí `loop-invert`.

Así que, para que una rutina se optimice como función:

- llámala `__function_algo`, y da un nombre así a cada rutina propia;
- termínala con `ret`, y pon sus datos bajo etiquetas a las que no siga ninguna instrucción antes de la siguiente función;
- si tiene variables locales, usa el marco que usan los compiladores (`push BP`, `mov BP, SP`, `isub SP, n`, y `mov SP, BP`, `pop BP` al final);
- si ningún punto del archivo conserva un registro a través de una llamada, dilo con `;@hints 1 abi=caller-save` ([capítulo 16](16-what-compilers-tell-the-optimizer.es.md#la-convención-de-llamada)). Sin eso, v32opt supone lo contrario y guarda los registros que toma.

## La forma de un bucle

Las pasadas de bucle reconocen el bucle que escribe un compilador para `for( i = 0; i < n; i++ )`:

```asm
.sum_start:
  mov Rc, Ri                    ; o una carga de la palabra del contador en el marco
  ilt Rc, 64                    ; frente a una constante o un registro
  jf Rc, .sum_end
  ...                           ; el cuerpo
  iadd Ri, 1                    ; el avance, al final
  jmp .sum_start
.sum_end:
```

**Los nombres le importan a una pasada.** `promote-loops`, que mantiene las variables de un bucle en registros dentro de una función que hace llamadas, solo toma una etiqueta como cabecera de un bucle si su nombre termina en `_start`, `_for` o `_while`, con o sin un número detrás (`.sum_start`, `__for_3_start`). `var/names.asm` llama al bucle `_sum_loop` y mide lo mismo que `shapes.asm`, porque esa función no hace ninguna llamada y `promote-regs` hace el trabajo. Añade una llamada al bucle y el nombre decide:

| `shapes.asm` con una llamada en el bucle | `-O2` | `-O3` |
|---|---|---|
| `var/call.asm`: la función llamada no tiene lista `clobbers=` | 1430 ciclos | 1302 ciclos |
| `var/clob.asm`: con `abi=caller-save` y `clobbers=none`, bucle `.sum_start` | 1113 | 1049 |
| `var/clob-plain.asm`: lo mismo, bucle `_sum_loop`, salida `_sum_done` | 1430 | 1302 |
| `var/clob-mixed.asm`: bucle `_sum_loop`, salida `.sum_end` | 1430 | 1430 |

La última fila mezcla los dos tipos de etiqueta. Una etiqueta `.local` pertenece a la última etiqueta ordinaria anterior, así que una etiqueta que v32opt añadiera después de `_sum_loop` dejaría `.sum_end` fuera de alcance. Las pasadas de bucle que añaden o eliminan etiquetas no tocan un bucle así. Usa etiquetas `.local` para todo el bucle, u ordinarias para todo el bucle.

> [!NOTE]
> Antes de `20261205-dev`, `-O3` sí añadía su etiqueta ahí, y la salida no se ensamblaba (`undefined label`).

**El avance va al final.** En [`regs.asm`](examples/ch17-shapes/regs.asm), que lo mantiene todo en registros, el bucle termina con `iadd R1, 1`, `iadd R3, 1`, `jmp`, donde `R3` es el contador. `-O3` lo desenrolla: 912 ciclos se convierten en 707. Con los dos `iadd` al revés (`var/regs-step.asm`), el bucle se sigue invirtiendo pero ya no se desenrolla: 848. Un límite en un registro en lugar de una constante (`var/regs-bound.asm`, `ilt R2, R4`) también se desenrolla: 725.

## Punteros al marco

Una palabra cuya dirección se toma puede alcanzarse con cualquier carga o guardado a través de un puntero, así que se queda en memoria, y sin una pista v32opt supone eso de **todas** las palabras de una función con un solo `lea`. `var/lea.asm` vuelve a leer la suma terminada a través de una dirección:

```asm
.sum_end:
  lea R0, [BP-2]
  mov R0, [R0]
```

`var/lea-listed.asm` dice qué palabra es: `;@fn __function_total escapes=-2`.

| | `-O2` | `-O3` |
|---|---|---|
| `var/lea.asm` | 1303 ciclos | 1175 ciclos |
| `var/lea-listed.asm` | 1113 | 732 |

Con la palabra en la lista, las demás variables locales vuelven a pasar a registros en `-O2`, y `-O3` desenrolla el bucle, cosa que solo puede hacer cuando la suma y el contador están en registros.

## Registros a mano

También puedes hacer tú la promoción. [`hand.asm`](examples/ch17-shapes/hand.asm) lo mantiene todo en registros, recorre un puntero, cuenta hacia atrás y hace la prueba al final:

```asm
_total:
  mov R0, 0                     ; suma
  mov R1, 0x2000                ; puntero
  mov R2, 64                    ; palabras que faltan
_add:
  mov R3, [R1]
  iadd R0, R3
  iadd R1, 1
  isub R2, 1
  jt R2, _add
  ret
```

| programa | tal como está escrito | `-O3` |
|---|---|---|
| `shapes.asm`: la forma del compilador, variables locales en memoria | 1302 ciclos, 66 palabras | 651, 80 |
| `hand.asm`: registros, a mano | 713, 34 | 713, 34 |
| `regs.asm`: registros, con la forma de bucle del compilador | 912, 46 | 707, 83 |
| `hand-unrolled.asm`: `hand.asm`, cuatro palabras por vuelta | 569, 43 | 569, 43 |

`hand.asm` ejecuta cinco instrucciones por palabra, y `-O3` no encuentra nada que cambiar en él. Los bucles desenrollados que v32opt construye a partir de `shapes.asm` ejecutan 15 instrucciones por cuatro palabras, así que acaban por delante de ese bucle, partiendo de un código fuente mucho más largo y que mantiene sus variables en memoria. El mismo desenrollado hecho a mano necesita 11, y queda por delante de ambos, con aproximadamente la mitad de palabras que las salidas de `-O3`.

Nada de esto dice qué escribir. Dice qué esperar:

- el código compacto escrito a mano puede ganar poco o nada con v32opt, como `hand.asm`;
- el código sencillo con la forma del compilador gana mucho, pero no tiene por qué llegar a lo que escribirías con cuidado;
- mide ([capítulo 14](14-the-optimizer-as-a-lab-partner.es.md#el-banco-de-pruebas)) en lugar de adivinar.

## Mantener el código fuera de su alcance

A veces lo que importa son las propias instrucciones: un retardo de duración conocida, una secuencia que contaste a mano, una tabla de instrucciones que otra cosa parchea o recorre paso a paso.

**Una etiqueta simple no basta.** Las pasadas de mirilla se aplican a todo el código. [`exact.asm`](examples/ch17-shapes/exact.asm) no tiene ninguna función:

```asm
_start:
  mov R1, 5
  mov R1, R1
  imul R1, 8
  iadd R1, 0
  mov [0x1000], R1
  hlt
```

y `-O2` escribe

```asm
_start:
    MOV R1, 40
  mov [0x1000], R1
  hlt
```

6 ciclos se convierten en 3, con el mismo resultado. Si esos seis debían tardar seis ciclos, eso está mal.

Lo que puedes hacer, de lo más limitado a lo más seguro:

| Para conservar | Usa |
|---|---|
| una carga o un guardado, exactamente tantas veces como está escrito | `;@v` en él ([capítulo 16](16-what-compilers-tell-the-optimizer.es.md#accesos-volátiles)) |
| un tipo de cambio fuera, en toda la compilación | `-fno-NAME` ([capítulo 7](07-when-something-breaks.es.md)) |
| las instrucciones de una rutina, sea cual sea el nivel | ponla en un archivo propio, ensámblala a un archivo objeto y no le pases nunca ese archivo a v32opt (ver más abajo) |
| unas pocas líneas, en un archivo que v32opt recibe sin expandir | escríbelas como una `%macro` y llámala: v32opt deja tal como están escritas cada llamada y el cuerpo de una macro definida en el archivo ([más abajo](#macros-y-archivos-de-inclusión); no cuando la compilación expande antes las macros, como hacen los scripts generados) |

No hay ninguna pista que diga «deja estas líneas en paz».

**Las funciones que nada nombra se eliminan.** A partir de `-O2`, `dce` descarta una rutina `__function_` cuando ninguna instrucción, tabla `pointer` ni línea `global` la nombra a ella o a una etiqueta de su interior. [`keep.asm`](examples/ch17-shapes/keep.asm) tiene tres rutinas que ningún `call` nombra:

| rutina | cómo se nombra | en `-O2` |
|---|---|---|
| `__function_by_register` | `mov R1, __function_by_register`, y después `call R1` | se conserva |
| `__function_exported` | `global __function_exported` | se conserva |
| `__function_unused` | de ninguna forma | se elimina |

Una dirección que tu programa calcula, por ejemplo la etiqueta de una rutina más un desplazamiento dentro de una tabla de rutinas, solo nombra la etiqueta de la expresión. Nombra cada entrada que necesites en una tabla `pointer`, o desactiva la pasada con `-fno-dce`.

> [!NOTE]
> Antes de `20261205-dev`, una línea `global` escrita junto a su rutina, después de otra rutina sin usar, se pasaba por alto, y la rutina exportada se eliminaba. Las líneas al principio del archivo, donde las ponen los compiladores, siempre se leían.

## Macros y archivos de inclusión

v32opt no tiene preprocesador. Lee el único archivo que le das y no abre sus archivos `%include`, así que una línea que llama a una macro definida en uno de ellos es una línea en cuyo interior no puede ver. [`score.asm`](examples/ch17-shapes/score.asm) muestra tres números mediante `SHOW`, una macro de [`score.inc`](examples/ch17-shapes/score.inc) que pasa su segundo argumento a una rutina en `R0`:

```asm
_start:
    mov   R1, [0x1000]
    SHOW  0, R1
    mov   R1, [0x1001]
    SHOW  10, R1
    mov   R1, [0x1002]
    SHOW  20, R1
    hlt
```

Desde v32opt `20261218-dev`, una llamada a una macro es **código desconocido**. Como una `call` a una rutina que v32opt no puede ver, puede leer y cambiar cualquier registro y cualquier palabra de memoria, y ninguna pasada reescribe la línea. `-O2` deja `_start` tal como está escrito, y `-v` dice por qué:

```text
3 macro call line(s) treated as unknown code (first: "SHOW  0, R1"); expanding them first (v32as -E -P) lets v32opt optimize around them.
```

El cuerpo de un bloque `%rep` también es código desconocido, y el cuerpo de una `%macro` definida en el archivo que recibe v32opt se deja exactamente como está escrito.

> [!WARNING]
> Las versiones anteriores a `20261218-dev` tomaban una llamada a una macro por una línea de datos, que no usa ningún registro. Con `-O2`, v32opt `20270101-release` borra `mov R1, [0x1000]` y `mov R1, [0x1001]` de `_start`, porque nada de lo que ve lee `R1` antes de la siguiente carga, y el programa muestra números equivocados. Con esas versiones, dale a v32opt solo el archivo expandido.

El código desconocido es seguro, pero v32opt no aprende nada de él. Para que vea cada instrucción, expande antes el archivo, como hacen los scripts de compilación generados ([capítulo 4](04-the-optimized-twin.es.md#de-qué-está-hecho-el-gemelo)):

```sh
v32as -E -P --keep-locals -c score.asm -o obj/scorePre.asm
v32opt obj/scorePre.asm -O2 -o obj/scoreOpt.asm
```

## Mezclar con código compilado

El ejemplo [`mixed/`](../v32as/examples/ch16-advanced/mixed/) de la [serie de v32as](../v32as/16-advanced-features.es.md) es un cartucho hecho de un archivo C y un archivo de ensamblador, cada uno ensamblado a un archivo objeto y enlazados con `v32asld`. `main` y `wave` están en C; `bar_height` y `clamp` están en ensamblador, y `bar_height` llama a `wave`. Los dos lados se encuentran en una convención:

- el argumento `i` está en `[BP+2+i]` después del prólogo habitual, y el resultado vuelve en `R0`;
- ningún registro sobrevive a una llamada: quien llama guarda lo que todavía necesita;
- las funciones se llaman `__function_NAME`, y las líneas `global` y `extern` dicen cuáles cruzan de un lado a otro.

Optimizar no cambia nada de esto, pero encarece romperlo. Un ensamblador que, por casualidad, cuenta con que un registro sobreviva a una llamada a una función de C puede funcionar con la compilación sin optimizar y fallar con la optimizada, que usa más registros.

[`mixed.sh`](examples/ch17-shapes/mixed.sh) compila el cartucho de tres formas y mide un fotograma:

```sh
$ sh mixed.sh
as compiled: 1075 cycles a frame, same picture
C object optimized: 842 cycles a frame, same picture
both objects optimized: 772 cycles a frame, same picture
```

En el fondo es la compilación normal con v32opt delante de `v32as`:

```sh
v32cc --no-build-scripts --asm-objects --rom-xml obj/mixed.xml -o obj/mixed.asm mixed.c
v32opt obj/mixed.asm -O3 -o obj/mixedO.asm
v32as -C obj/mixedO.asm -o obj/mixedO.v32ob
v32as -C bars.asm -o obj/bars.v32ob            # no se le pasa a v32opt
v32asld -o obj/mixed.vbin obj/mixedO.v32ob obj/bars.v32ob
packrom obj/mixed.xml -o bin/mixed.v32
```

Tres cosas que tener en cuenta:

- **v32opt ve un archivo cada vez.** Al optimizar el archivo objeto de C, no sabe nada de `bar_height` y supone que la llamada puede cambiarlo todo. Eso es seguro.
- **`global` es lo que conserva `wave`.** Nada en el archivo C la llama. v32cc escribe una línea `global __function_wave`, y `dce` conserva la función gracias a ella. Quita la línea y `-O3` elimina `wave`, y `v32asld` informa `undefined reference to '__function_wave'`. Los archivos escritos a mano que se optimizan necesitan igualmente sus líneas `global`.
- **El archivo de ensamblador lo eliges tú.** Si se lo pasas a v32opt, `bars.asm` recibe una copia de `clamp` dentro de `bar_height`, lo que aquí ahorra 70 ciclos por fotograma. La propia `clamp` se queda, porque es `global`. Si lo dejas fuera, sus instrucciones son exactamente las que escribiste.

## Resumen

- Llama a las rutinas `__function_*` para que se traten como funciones; usa el marco de los compiladores si tienen variables locales.
- Escribe los bucles con la prueba al principio, el avance al final y etiquetas `.local` que terminen en `_start` y `_end`. No mezcles etiquetas `.local` y ordinarias en un mismo bucle.
- Un solo `lea` mantiene en memoria todas las variables locales, salvo que `escapes=` enumere las palabras.
- Un bucle compacto escrito a mano puede pasar sin cambios. El código con forma de compilador gana más.
- Las pasadas de mirilla se aplican a todo el código. La forma segura de conservar las instrucciones tal como están escritas es un archivo objeto que v32opt nunca ve.
- v32opt no expande macros. Una llamada a una macro es código desconocido que puede usar cualquier registro; expande antes el archivo (`v32as -E -P`) para que v32opt vea su interior.
- En un cartucho mixto, sigue la convención de llamada al pie de la letra y conserva las líneas `global`.

---

Anterior: [Lo que los compiladores le dicen al optimizador](16-what-compilers-tell-the-optimizer.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [Ajuste, perfiles y pruebas de rendimiento](18-tuning-profiles-and-benchmarks.es.md)
