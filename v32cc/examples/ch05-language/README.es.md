[English](README.md) | **Español** | [Français](README.fr.md)

# ch05-language: los programas del capítulo 5

Acompaña al [capítulo 5, C en Vircon32](../../05-c-on-vircon32.es.md).

```sh
$ v32cc sizes.c -o obj/sizes.asm --rom-xml obj/sizes.xml && ./Make.sh      # bin/sizes.v32
$ v32sim -B StandardBios.v32 bin/sizes.v32                                  # o cualquier emulador de Vircon32
```

| Archivo | Qué muestra |
|---|---|
| `show.h` | la diminuta consola de texto a través de la que imprimen los programas |
| `sizes.c` | `sizeof` de cada tipo, direcciones y `memcpy`/`memset` en palabras, cadenas |
| `chars.c` | `char` nunca se desborda; `signed char`, `unsigned char` y `short` sí |
| `ints.c` | `int`, `unsigned`, `long long` (avisa), la división, `>>` (compílalo también con `--stock-mode`) |
| `floats.c` | un único tipo flotante, conversiones, las funciones de `math.h` |
| `cost.c` | lo que cuestan las operaciones en ciclos, medido con el contador de ciclos |
| `traps.c` | división por cero (A) y una lectura a través de `NULL` (B): la pantalla de error de la BIOS |
| `nulls.c` | `NULL` es -1; pruébalo con `--null 0` |
| `structs.c` | valores de struct, un array de structs, inicializadores designados, literales compuestos |
| `rom.c` | dónde viven los datos `const`, las globales inicializadas y las locales estáticas (prueba `--stock-mode`) |
| `flow.c` | `enum`, `switch` (una tabla de saltos), `?:`, `static`, `inline` |
| `stockstyle.c` | las costumbres del dialecto oficial: `int[ 5 ] table`, `void main`, `asm { }` |
| `dialect.c` | **pensado para fallar** (`// v32ref: expect-fail`): tres cosas que solo acepta el dialecto oficial; compila con `--stock-mode` |
| `warnings.c` | compila, con avisos de casi todos los tipos: `v32cc -Wall -Wint-conversion -Wunused-argument warnings.c -o obj/warnings.asm` |

`dialect.c` y `warnings.c` sirven para leer los mensajes del compilador; no son cartuchos que merezca la pena ejecutar. Limpia con `rm -rf bin obj Make.sh Make.bat`.
