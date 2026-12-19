[English](README.md) | **Español** | [Français](README.fr.md)

# scroller: el programa del capítulo 12

Acompaña al [capítulo 12, Tutorial: Scroller](../../12-tutorial-scroller.es.md). Es **Starfall**, el juego especificado en [starfall.md](../../../starfall.es.md).

```sh
$ python3 -I make_assets.py                                                      # assets/ (incluidos en el repositorio)
$ V32BASIC scroller.bas -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh   # bin/scroller.v32
$ v32sim -r --fast --max-frames=6000 --input='START@100-102,A@110-6000,START@700-701,START@760-761' \
         --screenshot-at=100-5900/50,705,740 --screenshot-file=/tmp/bas-%d.png bin/scroller.v32
```

La última orden es la ejecución que el capítulo compara con la compilación en C, captura a captura.

| Archivo | Qué es |
|---|---|
| `scroller1.bas` a `scroller3.bas` | los pasos: cámara, parallax y suelo; la nave y sus disparos; oleadas, enemigos y las reglas, sin sonido ni pantallas |
| `scroller.bas` | el juego terminado: el paso 3 más música y efectos, el título, la pausa, el nivel 2 y la pantalla final |
| `assets/layout.bi`, `assets/terrain1.bi`, `assets/terrain2.bi` | generados por `make_assets.py`: las texturas y un `SPRITEDEF` para cada imagen; los dos mapas como `DATA` |
| `make_assets.py` | escribe `assets/`: `sheet.png`, `backdrop.png`, los cinco archivos WAV y los tres archivos `.bi` |

Los pasos 1 a 3 no tienen sonido. Compila un programa cada vez: `Make.sh` se reescribe para cada programa que traduces. Limpia con `rm -rf bin obj Make.sh Make.bat`.
