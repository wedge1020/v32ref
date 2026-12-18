[English](README.md) | **Español** | [Français](README.fr.md)

# Snake (v32as)

El programa del [capítulo 12](../../12-tutorial-snake.es.md).

| Archivo | Qué es |
|---|---|
| `snake.asm` | el juego terminado |
| `steps/step1.asm` .. `steps/step7.asm` | los programas intermedios del capítulo; todos se compilan y se ejecutan (el paso 8 es `snake.asm`) |
| `make_assets.py` | escribe `assets/snake.png` (Python 3, solo la biblioteca estándar) |
| `assets/snake.png` | la hoja de sprites: 7 tiles de 20 x 20 píxeles en una fila |

Compilar y ejecutar (desde esta carpeta, o desde `steps/` para un paso):

```sh
v32as --build-scripts -o obj/snake.vbin snake.asm
./Make.sh
v32sim -B StandardBios.v32 bin/snake.v32
```

La cruceta dirige, START empieza. La mejor puntuación se guarda en la tarjeta de memoria: dale una a v32sim
con `-M card.bin` (crea una en blanco con `python3 ../ch14-data/make_card.py card.bin`).
Ejecutado en v32sim con entrada por script (`--input`).
