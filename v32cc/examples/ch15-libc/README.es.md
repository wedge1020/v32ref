[English](README.md) | **Español** | [Français](README.fr.md)

# ch15-libc: los programas del capítulo 15

Acompaña al [capítulo 15, La biblioteca de C](../../15-the-c-library.es.md). Todos los programas de aquí son **hosted**: se compilan con `--hosted`, que añade las cabeceras de la biblioteca de C y enlaza `libc.v32a`.

```sh
$ v32cc --hosted hello.c -o obj/hello.asm --rom-xml obj/hello.xml && ./Make.sh      # bin/hello.v32
$ python3 sizes.py /path/to/v32cc            # lo que cuestan los programas de cost/, según la propia salida del compilador
```

`Make.sh` se reescribe para cada programa que compilas, así que compílalos de uno en uno. El script generado recuerda `--hosted`.

| Archivo | Qué es |
|---|---|
| `hello.c` | `printf` en el terminal de texto: la conexión (`v32_stdio_terminal`), los formatos, `puts` |
| `heap.c` | `malloc`, `free`, las cifras del propio montón (`v32_heap_info`), y luego una arena de `<v32arena.h>` con una marca y una liberación |
| `strmath.c` | cadenas, `strtod`, `qsort`, `strtok`, `sqrt` y `printf` de coma flotante: una pequeña herramienta en modo texto |
| `journal.c` | archivos en la tarjeta de memoria: `fopen`, `fprintf`, `fgets`, `rename`, `remove`, con la tarjeta elegida mediante `v32_card_use` |
| `measure.c` | ciclos por llamada de `putchar`, `puts`, `printf`, `snprintf`, un vaciado y `malloc`, según el contador de ciclos |
| `bounce.c` | curses en la consola, con una fuente de teclas que lee el mando |
| `cost/*.c` | el mismo programa pequeño compilado de ocho formas, para la tabla de costes del capítulo (el de la arena y los dos oficiales *no* son hosted) |
| `sizes.py` | compila `cost/*.c` e imprime una estimación de las palabras de ROM de cada uno, su RAM y el número de funciones conservadas |

Limpia con `rm -rf bin obj Make.sh Make.bat`.
