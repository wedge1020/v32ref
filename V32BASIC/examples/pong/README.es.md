[English](README.md) | **Español** | [Français](README.fr.md)

# pong: el programa del capítulo 10

Acompaña al [capítulo 10, Tutorial: Pong](../../10-tutorial-pong.es.md).

```sh
$ python3 -I make_assets.py                                                      # assets/ (incluidos en el repositorio)
$ v32basic pong.bas -o obj/pong.vbin --rom-xml=obj/pong.xml && ./Make.sh        # bin/pong.v32
$ v32sim -r --fast --max-frames=8000 --input='UP@20,START@40-41' bin/pong.v32    # una partida del ordenador contra el ordenador
```

| Archivo | Qué es |
|---|---|
| `pong1.bas`, `pong2.bas` | los pasos: la pista y dos palas; una pelota, los rebotes y la puntuación, para dos jugadores |
| `pong.bas` | el juego terminado: la pantalla de título, un jugador controlado por el ordenador, sonido, pausa y efectos |
| `make_assets.py` | escribe `assets/pong.png` y los cuatro archivos WAV |

Compila un programa cada vez: `Make.sh` se reescribe para cada programa que traduces. Limpia con `rm -rf bin obj Make.sh Make.bat`.
