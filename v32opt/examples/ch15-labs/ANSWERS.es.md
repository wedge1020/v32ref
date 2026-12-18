[English](ANSWERS.md) | **Español** | [Français](ANSWERS.fr.md)

# Capítulo 15: respuestas resueltas

Los laboratorios están en el [capítulo 15](../../15-labs.es.md). Cada número de aquí lo imprimió `lab.sh` con v32opt `20261207-release`;
`sh check.sh` vuelve a ejecutar los laboratorios y las respuestas.

> [!WARNING]
> A partir de aquí hay spoilers. Intenta hacer un laboratorio antes de leer su respuesta.

## Contenido

- [Laboratorio 1 — ¿Qué instrucciones desaparecen?](#laboratorio-1--qué-instrucciones-desaparecen)
- [Laboratorio 2 — ¿En qué orden?](#laboratorio-2--en-qué-orden)
- [Laboratorio 3 — ¿Por qué se quedó?](#laboratorio-3--por-qué-se-quedó)
- [Laboratorio 4 — Cuenta antes de ejecutar](#laboratorio-4--cuenta-antes-de-ejecutar)
- [Laboratorio 5 — Un atajo que está mal](#laboratorio-5--un-atajo-que-está-mal)
- [Laboratorio 6 — Supera a `-O3`](#laboratorio-6--supera-a--o3)
- [Laboratorio 7 — El bucle que el optimizador no puede mejorar](#laboratorio-7--el-bucle-que-el-optimizador-no-puede-mejorar)

## Laboratorio 1 — ¿Qué instrucciones desaparecen?

[`answers/lab1-which.asm`](answers/lab1-which.asm): 36 palabras y 21 ciclos pasan a ser 18 palabras y 10 ciclos.

| Línea tal como está escrita | En `-O1` | Pasada |
|---|---|---|
| `mov R2, R1` | desaparece: nada lee `R2` una vez resueltas las dos líneas siguientes | `peephole-dead-regs` |
| `mov R1, R2` | desaparece: `R1` ya lo contiene | `peephole-movs` |
| `iadd R1, 0` | desaparece | `peephole-algebra` |
| `mov R3, 10` / `iadd R3, 3` / `iadd R3, 5` | `mov R3, 18` | `peephole-immediates`, y luego `peephole-immediate-prop` |
| `mov R4, [0x1001]` / `mov [0x1002], R4` | `mov [0x1002], R1` | `peephole-forwarding`, `peephole-copies` |
| `push R4` / `pop R4` | desaparece | `peephole-pairs` |
| `imul R4, 1` | desaparece | `peephole-reduce` |
| `jmp _next` | desaparece: salta a la línea siguiente | `peephole-jumps` |
| el primer `mov [0x1003], R5` | desaparece: se sobrescribe antes de que nada lo lea | `peephole-dead-stores` |

La etiqueta `_next` se queda. No ocupa espacio ni tiempo.

## Laboratorio 2 — ¿En qué orden?

| Cambio | Pasada (lugar en la ronda) | Línea |
|---|---|---|
| 1 | `peephole-forwarding` (2) | C: la carga pasa a ser `MOV R2, R1` |
| 2 | `peephole-immediates` (3) | D y E pasan a ser `IADD R3, 5` |
| 3 | `peephole-reduce` (4) | B: `imul R1, 2` pasa a ser `IADD R1, R1` |
| 4 | `peephole-algebra` (5) | A desaparece |
| 5 | `peephole-immediate-prop` (10) | `mov R3, 1` y el resultado del cambio 2 pasan a ser `MOV R3, 6` |
| 6 | `peephole-copies` (14) | el almacenamiento de `R2` almacena `R1` en su lugar |
| 7 | `peephole-copies` (14) | `MOV R2, R1`, que ya nadie lee, desaparece |
| 8 | `peephole-jumps` (17) | F desaparece |

Los ocho ocurren en la primera ronda: todo lo que un cambio necesita ya está hecho para entonces, por una pasada que va antes
en la ronda o por la misma pasada. El cambio 5 necesita el cambio 2, el cambio 6 necesita el cambio 1 y el cambio 7 necesita el cambio 6. El programa pasa de 26 palabras y 14 ciclos a 15 palabras
y 9.

## Laboratorio 3 — ¿Por qué se quedó?

[`answers/lab3-walls.asm`](answers/lab3-walls.asm): tras `-O1`, 74 palabras y 50 ciclos pasan a ser 67 palabras y 43.

**`_a`: una etiqueta.** El salto hacia atrás llega a `_a_loop`, y una pasada de mirilla no lleva nada a través de una etiqueta a la
que algo salta. Las pasadas de promoción de `-O2` tampoco ayudan: mueven palabras del **marco** (`[BP-n]`) a registros, y
`0x1000` no es una de ellas. La respuesta hace a mano lo que hace la promoción:

```asm
_a:
  mov R2, 3                     ; la cuenta vive en R2 durante todo el bucle
_a_loop:
  isub R2, 1
  jt R2, _a_loop
  mov [0x1000], R2              ; y va a memoria una sola vez, al final
  ret
```

Esto solo es correcto porque nada más lee `0x1000` mientras se ejecuta el bucle.

**`_b`: una llamada.** `_visit` podría escribir en `0x1001`. No lo hace, pero v32opt no lleva una palabra de memoria a través de un `call`.
Vuelve a leerla antes de la llamada, donde el reenvío puede convertir la carga en `MOV R2, R1`:

```asm
  mov [0x1001], R1
  mov R2, [0x1001]
  call _visit
  mov [0x1003], R2
```

Has añadido un hecho que v32opt no usaba: `_visit` no toca `R2` ni `0x1001`. Si alguien cambia `_visit`, hay que
volver a hacer este razonamiento.

**`_c`: un almacenamiento a través de un puntero.** `mov [R6], R3` podría almacenar en cualquier sitio, `0x1004` incluido. `main` siempre pasa
`0x1005` en `R6`, pero una pasada de mirilla lee una función cada vez y no puede saberlo. Si puedes prometerlo, escribe
la dirección explícitamente:

```asm
  mov [0x1005], R3
```

Ahora los dos almacenamientos tienen dos direcciones constantes distintas, `-O1` sabe que no pueden ser la misma palabra, y la carga
pasa a ser una constante. El `mov R6, 0x1005` de `main` también puede desaparecer. Subir la carga por encima del otro almacenamiento también cumple el objetivo,
con una palabra más.

**`_d`: la que tiene que quedarse.** La dirección de `R2` se calcula mientras se ejecuta el programa, a partir de una palabra de memoria, y
resulta ser `0x1007`: el almacenamiento a través de `R2` cambia justo la palabra que se vuelve a leer. Sin la carga, `0x1008`
recibiría 11 en lugar de 12. v32opt no puede conocer la dirección, así que conserva la carga, aquí con razón. La conservaría con el mismo
cuidado si `R2` apuntara a otro sitio.

## Laboratorio 4 — Cuenta antes de ejecutar

| Compilación | Instrucciones por vuelta | Ciclos |
|---|---|---|
| tal como está escrito | 13 (3 de prueba, 10 de cuerpo) | 673 |
| `-O1` | 12 | 622 |
| `-O2` | 8 (3 de prueba, 5 de cuerpo) | 420 |
| `-O3` | 19 cada **cuatro** vueltas, luego 7 por vuelta | 265 |

- **Tal como está escrito:** 2 (`call`, `hlt`) + 7 (`main`) + 7 (`squares` hasta el bucle) + 50 × 13 + 3 (la última prueba) + 4 (el
  final de `squares`).
- **`-O1`:** uno de los dos `mov R0, 0` desaparece (1 ciclo). En el bucle, `mov R1, [BP-2]` / `imul R0, R1` pasa a ser
  `imul R0, R0` (1 ciclo × 50).
- **`-O2`:** `i` y la suma viven en `R4` y `R5`. El cuerpo es `mov`, `imul`, `iadd`, `iadd`, `jmp`. `main` pierde su
  marco; `squares` gana dos `push` y dos `pop`. 2 + 3 + 6 + 51 × 3 + 50 × 5 + 6 = 420.
- **`-O3`:** una guarda de 3, luego 12 vueltas del bucle desenrollado (4 × 4 instrucciones de cuerpo y una prueba de 3) para `i` =
  0 a 47; la prueba del bucle original (3), y luego 2 vueltas de 7 para 48 y 49. 2 + 3 + 6 + 3 + 12 × 19 + 3 + 2 × 7 + 6 =
  265. El programa ocupa 67 palabras, más que las 53 con las que empezó.

`-Os` da las cifras de `-O2`: deja fuera las pasadas de bucles.

## Laboratorio 5 — Un atajo que está mal

−100 y −7 fallan; 100 y 7 pasan, que es como algo así sobrevive a las pruebas. `SHL` con una cuenta negativa es un
desplazamiento **lógico** a la derecha: entran ceros por arriba, así que un número negativo se convierte en uno positivo grande (−100 da
536870899). `and R2, 7` conserva los tres bits bajos de la representación en complemento a dos, que para −100 son 4, donde C dice −4.
Incluso un desplazamiento que conservara el signo redondearía hacia abajo (−7 da −1), mientras que la división de C redondea hacia cero (0).

La reparación ([`answers/lab5-shortcut.asm`](answers/lab5-shortcut.asm)):

```asm
  idiv R2, 8
  ...
  imod R2, 8
```

Cuesta 43 ciclos, **exactamente lo que costaba el atajo**. Cada instrucción tarda un ciclo en esta consola, así que no había
nada que ganar. v32opt lo sabe: reduce algunas multiplicaciones y divisiones por 0, 1 y 2, y deja una división por
8 como división.

En `-O3` el archivo roto sigue imprimiendo los resultados incorrectos, en 32 ciclos, porque `_split` se expande en línea en sus cuatro llamadas.
El optimizador conserva lo que hace un programa. Un error es algo que hace.

## Laboratorio 6 — Supera a `-O3`

[`answers/lab6-beat.asm`](answers/lab6-beat.asm): 298 ciclos, frente a 841 tal como está escrito y 345 en `-O3`.

```asm
__function_distance:            ; R0 suma, R1 y R2 recorren las tablas, R5 cuenta hacia atrás
  mov R0, 0
  mov R1, _a
  mov R2, _b
  mov R5, 32
__distance_start:
  mov R3, [R1]
  mov R4, [R2]
  isub R3, R4
  iabs R3                       ; la consola tiene una instrucción para esto
  iadd R0, R3
  iadd R1, 1
  iadd R2, 1
  isub R5, 1
  jt R5, __distance_start       ; un salto por vuelta, y ninguna comparación
  ret
```

Nueve instrucciones por valor: 32 × 9 = 288, y 10 para todo lo demás.

`-O3` llega lejos: las variables van a registros, dos punteros recorren las tablas, el `if( d < 0 )` del código fuente pasa a ser
`iabs`, y el bucle se desenrolla cuatro veces. Cada copia del cuerpo sigue costando 9 instrucciones, y la prueba del bucle 3
más por cada cuatro copias:

```asm
    mov R0, [R7]
    mov R1, [R8]
  isub R0, R1
    mov R4, R0                  ; d tiene un registro propio
    IABS R4
    iadd R6, R4
    IADD R7, 1
    IADD R8, 1
    iadd R5, 1                  ; i, que ya solo lee la prueba
```

- `d` es una variable del código fuente, así que el valor se copia a su registro antes de `iabs`, aunque nada lee `d`
  después de la suma;
- `i` se mantiene al día en cada copia, aunque con dos punteros solo la lee la prueba del bucle;
- los registros guardados y el marco cuestan unas cuantas instrucciones alrededor del bucle.

La versión a mano no tiene marco, cuenta hacia atrás para que `jt` sea toda la prueba, y aún se puede desenrollar a mano si quieres
ir más lejos.

## Laboratorio 7 — El bucle que el optimizador no puede mejorar

[`answers/lab7-unbeatable.asm`](answers/lab7-unbeatable.asm): 72 ciclos y 24 palabras.

```asm
__function_main:
  mov SR, _row                  ; la primera franja, desde el cartucho
  mov DR, 0x1000
  mov CR, 8
  movs
  mov SR, 0x1000                ; luego copia lo que ya está ahí:
  mov CR, 56                    ; DR está en 0x1008, y el origen se mantiene 8 palabras por detrás,
  movs                          ; así que cada palabra se escribe antes de leerse
  ret
```

`movs` copia una palabra por ciclo, hacia delante, y deja `DR` donde va la palabra siguiente. Así que, tras las ocho primeras palabras,
una copia de `0x1000` a `0x1008` lee, a partir de su novena palabra, palabras que ha escrito ella misma, y el patrón se
repite hasta donde diga `CR`. v32opt nunca escribe una instrucción de cadena en un programa.

El segundo objetivo tiene truco. Con estas líneas en una función propia, `__function_stripes`, se cumplen los ciclos (74)
pero `-O3` sigue haciendo dos cambios: `inline` pega la función dentro de `main`, y `dce` la elimina. La única forma de
no dejarle nada que hacer es hacerlo tú mismo. (Otra es hacer que la función sea algo que `inline` no acepte: más de 8
instrucciones. Dos almacenamientos añadidos después de las copias lo consiguen, con 76 ciclos: trabajo hecho solo para la puntuación).

"No puede mejorar" significa "este v32opt, en `-O3`, no encuentra nada". Es una afirmación sobre el optimizador, no una demostración sobre
el programa.
