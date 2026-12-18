[English](README.md) | **Español** | [Français](README.fr.md)

# Capítulo 3: una primera optimización

| Archivo | Qué es |
|---|---|
| `loops.c` | el programa en C |
| `loops.asm` | lo que v32cc escribió para él, con información de depuración y pistas para el optimizador (líneas `;@`) |

Ambos vienen sin cambios del propio conjunto de pruebas de v32opt (`testing/vars/loops.c` y
`testing/vars/loops.asm`), para que el capítulo no necesite ningún compilador. Para generar las
salidas del capítulo:

```sh
for L in O0 O1 O2 O3 Os; do v32opt loops.asm -$L -o obj/loops$L.asm; done
v32opt loops.asm -O2 -v -o obj/loopsO2.asm      # lo que hizo
v32opt loops.asm -O2 -d -g0 -o obj/debug.asm    # cada cambio, marcado
```

`obj/` y `loopsOpt.asm` son salidas; `make clean` en la raíz de v32ref
los elimina.
