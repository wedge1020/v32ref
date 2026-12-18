[English](15-labs.md) | **Español** | [Français](15-labs.fr.md)

# 15. Laboratorios

> **Itinerario:** estudiante (y el profesor). Lee primero el [capítulo 14](14-the-optimizer-as-a-lab-partner.es.md): los laboratorios usan sus dos scripts, `lab.sh` y `steps.sh`. Necesitas v32opt, v32as, `packrom` y v32sim.

Siete ejercicios, desde leer un listado hasta escribir código que el optimizador no puede mejorar. Cada uno es un archivo de [`examples/ch15-labs/`](examples/ch15-labs/). Trabaja sobre una copia si quieres conservar el original. Las respuestas resueltas están en [`examples/ch15-labs/ANSWERS.md`](examples/ch15-labs/ANSWERS.es.md); intenta el laboratorio antes de abrirlo, porque la mayor parte de lo que enseña un laboratorio está en las suposiciones equivocadas.

## Contenido

- [Cómo se evalúa un laboratorio](#cómo-se-evalúa-un-laboratorio)
- [Laboratorio 1 — ¿Qué instrucciones desaparecen?](#laboratorio-1--qué-instrucciones-desaparecen)
- [Laboratorio 2 — ¿En qué orden?](#laboratorio-2--en-qué-orden)
- [Laboratorio 3 — ¿Por qué se quedó?](#laboratorio-3--por-qué-se-quedó)
- [Laboratorio 4 — Cuenta antes de ejecutar](#laboratorio-4--cuenta-antes-de-ejecutar)
- [Laboratorio 5 — Un atajo que está mal](#laboratorio-5--un-atajo-que-está-mal)
- [Laboratorio 6 — Supera a `-O3`](#laboratorio-6--supera-a--o3)
- [Laboratorio 7 — El bucle que el optimizador no puede mejorar](#laboratorio-7--el-bucle-que-el-optimizador-no-puede-mejorar)
- [Resumen](#resumen)

## Cómo se evalúa un laboratorio

Un archivo de laboratorio dice lo que se pide en líneas de comentario, y [`lab.sh`](examples/ch14-partner/lab.sh) las comprueba:

| Línea en el archivo | Se cumple cuando |
|---|---|
| `; expect: 45 7 -1` | las palabras de `0x1000`, `0x1001`, ... contienen estos valores cuando el programa se detiene |
| `; goal: cycles 80` | el cartucho ejecuta como mucho 80 instrucciones |
| `; goal: words 30` | el programa ocupa como mucho 30 palabras |
| `; goal: unchanged` | `v32opt -O3` no encuentra nada que cambiar en el archivo |

Los resultados se comprueban siempre. Los objetivos se comprueban sobre la compilación que pidas: con opciones después del nombre del archivo, sobre la salida de v32opt. El estado de salida es 0 cuando se cumple todo, 1 cuando algo no se cumple y 2 cuando el archivo no compila.

```sh
$ cd examples/ch15-labs
$ sh ../ch14-partner/lab.sh lab1-which.asm
lab1-which, as written: results ok, 21 cycles, 36 words
  goal: at most 18 words: not met (36)
```

Eso es un laboratorio todavía sin terminar. Edita el archivo hasta que se cumplan los objetivos **y** los resultados sigan siendo correctos.

| Nivel | Laboratorios | Practicas |
|---|---|---|
| ★ | 1, 2 | leer lo que hacen las pasadas de mirilla |
| ★★ | 3, 4, 5 | por qué un cambio está o no permitido; contar ciclos |
| ★★★ | 6, 7 | escribir código mejor que el del optimizador |

> [!IMPORTANT]
> Los objetivos y los números de estos laboratorios son los de v32opt `20261207-release`. Un v32opt más nuevo puede encontrar más. `sh check.sh` en la carpeta ejecuta todos los laboratorios y todas las respuestas y dice qué ha cambiado.

## Laboratorio 1 — ¿Qué instrucciones desaparecen?

★ · [`lab1-which.asm`](examples/ch15-labs/lab1-which.asm)

```asm
__function_main:
  mov R1, 5
  mov R2, R1
  mov R1, R2
  iadd R1, 0
  mov R3, 10
  iadd R3, 3
  iadd R3, 5
  mov [0x1000], R3
  mov [0x1001], R1
  mov R4, [0x1001]
  mov [0x1002], R4
  push R4
  pop R4
  imul R4, 1
  jmp _next
_next:
  mov R5, 40
  mov [0x1003], R5
  mov [0x1003], R5
  ret
```

**Tarea.** Haz a mano lo que haría `-O1`. Edita el archivo: borra cada instrucción que creas que desaparece y reescribe cada una que creas que cambia. No añadas nada más.

**Objetivo.** 18 palabras, con los mismos cuatro resultados (`18 5 5 40`).

```sh
sh ../ch14-partner/lab.sh lab1-which.asm
```

**Después.** Compara con el optimizador: `v32opt lab1-which.asm -O1 -d -o out.asm`, sobre una copia sin editar. Nombra la pasada que hay detrás de cada línea que eliminaste, y busca una línea que eliminaste y que él conservó, o al revés.

## Laboratorio 2 — ¿En qué orden?

★ · [`lab2-order.asm`](examples/ch15-labs/lab2-order.asm)

```asm
__function_main:
  mov R1, 7
  iadd R1, 0                    ; A
  imul R1, 2                    ; B
  mov [0x1000], R1
  mov R2, [0x1000]              ; C
  mov [0x1001], R2
  mov R3, 1
  iadd R3, 2                    ; D
  iadd R3, 3                    ; E
  mov [0x1002], R3
  jmp _done                     ; F
_done:
  ret
```

**Tarea.** `-O1` hace ocho cambios en esta función. Antes de ejecutar nada, apúntalos **en el orden en que los hace v32opt**, cada uno con el nombre de su pasada. Necesitas la [tabla de la ronda](10-the-peephole-passes.es.md#cómo-se-ejecuta--o1), y hay que tener cuidado con una cosa: algunos cambios solo son posibles después de otros.

**Comprobación.**

```sh
sh ../ch14-partner/steps.sh -q lab2-order.asm -O1     # las pasadas, en orden
sh ../ch14-partner/steps.sh lab2-order.asm -O1        # cada cambio como un diff
```

**Puntúa** un punto por cada pasada en su sitio correcto.

## Laboratorio 3 — ¿Por qué se quedó?

★★ · [`lab3-walls.asm`](examples/ch15-labs/lab3-walls.asm)

Cuatro funciones, de `_a` a `_d`, vuelven a leer cada una una palabra que acaban de escribir. `-O1` deja las cuatro cargas donde están, y por tanto no cambia nada en absoluto:

```asm
_a:                             ; cuenta 0x1000 hacia atrás de 3 a 0
  mov R1, 3
  mov [0x1000], R1
_a_loop:
  mov R2, [0x1000]              ; <- esta carga
  isub R2, 1
  mov [0x1000], R2
  jt R2, _a_loop
  ret
```

**Tarea.** Para cada función, apunta **por qué** se queda la carga. Para tres de ellas, cambia después la función para que la carga deje de hacer falta, sin cambiar lo que guarda el programa. Una de las cuatro tiene que conservar su carga: di cuál, y qué saldría mal sin ella.

**Objetivo.** Como mucho 68 palabras después de `-O1`, con los mismos nueve resultados.

```sh
sh ../ch14-partner/lab.sh lab3-walls.asm -O1
```

**Pista.** En dos de las funciones basta con mover la carga unas líneas. ¿Qué necesita ver `-O1` entre un guardado y una carga de la misma palabra?

## Laboratorio 4 — Cuenta antes de ejecutar

★★ · [`lab4-count.asm`](examples/ch15-labs/lab4-count.asm)

`squares` suma `i * i` para `i` de 0 a 49. Está escrito como lo escribe un compilador, con las dos variables en el marco y la prueba al principio del bucle:

```asm
__squares_start:
  mov R0, [BP-2]                ; i
  ilt R0, 50
  jf R0, __squares_end
  mov R0, [BP-2]
  mov R1, [BP-2]
  imul R0, R1
  mov R1, [BP-1]                ; sum
  iadd R1, R0
  mov [BP-1], R1
  mov R0, [BP-2]
  iadd R0, 1
  mov [BP-2], R0
  jmp __squares_start
__squares_end:
```

(Los comentarios se han añadido aquí).

**Tarea.** Rellena esta tabla contando, antes de ejecutar nada. Para las compilaciones optimizadas puedes leer la salida (`v32opt lab4-count.asm -O2 -d -o out.asm`), pero no ejecutarla.

| Compilación | Instrucciones por vuelta | Ciclos, programa completo |
|---|---|---|
| tal como está escrito | | |
| `-O1` | | |
| `-O2` | | |
| `-O3` (cuidado: hay dos bucles) | | |

**Comprobación.**

```sh
sh ../ch14-partner/lab.sh -p lab4-count.asm -O2
```

**Puntúa** un punto por cada celda. Equivocarse en uno o dos ciclos suele significar una línea fuera del bucle; equivocarse en unos 50, una línea dentro.

## Laboratorio 5 — Un atajo que está mal

★★ · [`lab5-shortcut.asm`](examples/ch15-labs/lab5-shortcut.asm)

Alguien ha leído que un desplazamiento es más rápido que una división:

```asm
_split:
  mov R2, R0
  shl R2, -3                    ; "R0 / 8"
  mov [R1], R2
  mov R2, R0
  and R2, 7                     ; "R0 % 8"
  mov [R1+1], R2
  ret
```

`main` llama a `_split` con 100, 7, −100 y −7. Los resultados esperados son el cociente y el resto tal como los dan `/` y `%` de C.

**Tarea.** Ejecuta el laboratorio. Di qué entradas fallan y por qué, usando lo que hace [`SHL`](../asmref.es.md#shl) con un desplazamiento negativo. Repara `_split`.

**Objetivo.** Como mucho 43 ciclos, el coste del propio atajo.

**Después.** ¿Era el atajo más rápido que la división? Ejecuta también el archivo roto con `-O3` y explica qué hizo el optimizador con el error.

## Laboratorio 6 — Supera a `-O3`

★★★ · [`lab6-beat.asm`](examples/ch15-labs/lab6-beat.asm)

`distance` suma `|a[i] - b[i]|` sobre dos tablas de 32 valores que están en el cartucho. Está escrito como lo escribe un compilador, y v32opt hace mucho con él:

```sh
$ sh ../ch14-partner/lab.sh lab6-beat.asm
lab6-beat, as written: results ok, 841 cycles, 136 words
  goal: at most 310 cycles: not met (841)
$ sh ../ch14-partner/lab.sh lab6-beat.asm -O3
lab6-beat, -O3: results ok, 345 cycles, 178 words
  goal: at most 310 cycles: not met (345)
```

**Tarea.** Reescribe `__function_distance` a mano hasta que el programa, **tal como lo escribiste**, tarde como mucho 310 ciclos. Conserva `__function_main` y las dos tablas.

**Pistas,** en el orden en que probarlas:

1. Lee la salida de `-O3` y busca en ella el trabajo que el resultado no necesita.
2. v32opt ya ha convertido el `if` en [`iabs`](../asmref.es.md#iabs). ¿Qué instrucciones de su alrededor están ahí solo porque el código fuente mantiene `d` en una variable propia?
3. ¿Con cuántas instrucciones como mínimo se puede terminar un bucle?

## Laboratorio 7 — El bucle que el optimizador no puede mejorar

★★★ · [`lab7-unbeatable.asm`](examples/ch15-labs/lab7-unbeatable.asm)

`stripes` rellena 64 palabras a partir de `0x1000` repitiendo las 8 palabras de una tabla, `row[i % 8]`:

```sh
$ sh ../ch14-partner/lab.sh lab7-unbeatable.asm
lab7-unbeatable, as written: results ok, 1039 cycles, 53 words
  goal: at most 90 cycles: not met (1039)
  goal: -O3 changes nothing: not met (7 change(s))
```

**Tarea.** Reescribe el programa, conservando la tabla, para que tarde como mucho 90 ciclos **y** `v32opt -O3` no encuentre absolutamente nada que cambiar en él.

**Pistas.** Sesenta y cuatro palabras en 90 ciclos no dejan sitio para un bucle propio. Mira las [instrucciones de cadenas](../asmref.es.md#movs), y lo que pasa cuando el origen y el destino de una copia se solapan. Cuando los ciclos estén bien y el segundo objetivo siga sin cumplirse, `sh ../ch14-partner/steps.sh` te dirá qué sigue viendo v32opt.

## Resumen

- Un laboratorio es un archivo de ensamblador completo con líneas `expect` y `goal`; `lab.sh` lo evalúa, y su estado de salida es la nota.
- Predice primero. El optimizador está ahí para comprobar tu predicción, no para hacerla.
- Los muros del laboratorio 3 (una etiqueta, una llamada, un guardado a través de un puntero, una dirección calculada durante la ejecución) son los que encuentra todo optimizador de este tipo.
- El optimizador conserva el comportamiento de un programa, errores incluidos.
- Superarlo en un bucle suele significar saber algo que él no sabe: qué necesita el resultado, qué instrucción hace el trabajo, cómo pueden solaparse los datos.

Anterior: [El optimizador como compañero de laboratorio](14-the-optimizer-as-a-lab-partner.es.md) · Arriba: [Índice](README.es.md) · Siguiente: [Lo que los compiladores le dicen al optimizador](16-what-compilers-tell-the-optimizer.es.md)
