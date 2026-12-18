[English](README.md) | **Español** | [Français](README.fr.md)

# scroller: el programa del capítulo 12

Acompaña al [capítulo 12, Tutorial: un scroller](../../12-tutorial-scroller.es.md). Es **Starfall**, el juego especificado en [starfall.md](../../../starfall.es.md), escrito como sugiere el C sencillo.

```sh
$ python3 -I make_assets.py                                                   # assets/ (incluidos en el repositorio)
$ mkdir -p obj
$ v32cc scroller.c -o obj/scroller.asm --rom-xml obj/scroller.xml && ./Make.sh   # bin/scroller.v32
$ v32sim -r --fast --max-frames=1500 --input='START@100-102,A@110-1500,RIGHT@150-400,UP@420-470,DOWN@500-540' \
         --screenshot-at=300,500 --screenshot-file=/tmp/shot-%d.png bin/scroller.v32 </dev/null
```

| Archivo | Qué es |
|---|---|
| `scroller1.c` a `scroller8.c` | los pasos: cámara y parallax; el suelo; la nave; los disparos; niveles, oleadas y drones; tanques y disparos enemigos; colisiones y daño; sonido y música |
| `scroller.c` | el juego terminado: el paso 8 más las pantallas (título, juego con pausa, final) |
| `levels.h` | las oleadas, los dos niveles: tablas constantes |
| `art.h`, `pad.h`, `sfx.h`, `sounds.h` | texturas y funciones auxiliares de sprites y texto; la instantánea del mando (de ../snake); el gestor de sonido (adaptado de ../pong y ../ch09-sound: canales de efectos libres, música en bucle con pausa); las cinco indicaciones de sonido |
| `layouts.c` | no forma parte del juego: tres disposiciones de un pool y dos formas de pasar una ranura, compiladas para que el capítulo pueda contar sus instrucciones |
| `make_assets.py` | escribe `assets/`: `sheet.png`, `backdrop.png` y los cinco archivos WAV (byte a byte los de la compilación en C++), y los `layout.h`, `terrain1.h` y `terrain2.h` generados |

Los pasos 1 a 7 no tienen sonido y dejan fuera `sounds.h`. Compila y ejecuta un paso cada vez: `Make.sh` se reescribe para cada programa que compilas. Limpia con `rm -rf bin obj Make.sh Make.bat`.
