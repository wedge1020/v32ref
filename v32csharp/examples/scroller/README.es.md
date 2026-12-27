[English](README.md) | **Español** | [Français](README.fr.md)

# scroller: el programa del capítulo 14

Acompaña al [capítulo 14, Tutorial: un scroller](../../14-tutorial-scroller.es.md). Es **Starfall**, el juego especificado en [starfall.md](../../../starfall.es.md).

```sh
python3 -I make_assets.py                                    # assets/ and Terrain.cs (committed)
v32csharp scroller.cs Art.cs Level.cs Terrain.cs Actors.cs Ship.cs Enemies.cs World.cs Scenes.cs \
      -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh      # bin/scroller.v32
v32sim -r --fast --max-frames=5700 \
       --input='START@30-31,A@60-9000,UP@200-230,DOWN@500-520,RIGHT@700-900,UP@1100-1140,START@4000-4001,A@4100-9000' \
       --screenshot-at=40-5400/10 --screenshot-file=/tmp/cs-%d.png bin/scroller.v32
```

La última orden es una de las ejecuciones que el capítulo compara con la compilación en C++, captura a captura.

| Archivo | Qué es |
|---|---|
| `steps/step1.cs` a `steps/step3.cs` | los pasos: cámara, parallax y suelo; los actores, la reserva, la nave y sus disparos; oleadas, enemigos y las reglas, sin sonido ni pantallas |
| `scroller.cs` | el juego terminado: las líneas de cartucho y `Main` |
| `Art.cs`, `Level.cs`, `Actors.cs`, `Ship.cs`, `Enemies.cs`, `World.cs`, `Scenes.cs` | el resto del juego terminado |
| `Terrain.cs` | generado por `make_assets.py`: los dos mapas, una cadena por fila |
| `make_assets.py` | escribe `assets/` (`sheet.png`, `backdrop.png`, los cinco archivos WAV) y `Terrain.cs` |

Los pasos 1 a 3 no tienen sonido; compílalos desde dentro de `steps/`. Opciones: `-DGODMODE` hace que la nave no pueda ser alcanzada, `-DSHOW_STATS` muestra la memoria y los ciclos bajo la puntuación. Compila un programa cada vez: `Make.sh` se reescribe para cada programa que traduces. Limpia con `rm -rf bin obj Make.sh Make.bat`.
