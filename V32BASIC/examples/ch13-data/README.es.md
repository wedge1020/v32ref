[English](README.md) | **Español** | [Français](README.fr.md)

# ch13-data: el programa del capítulo 13

Acompaña al [capítulo 13, Datos, inclusiones y guardado](../../13-data-includes-and-saves.es.md).

```sh
$ V32BASIC data.bas -o obj/data.vbin --rom-xml=obj/data.xml && ./Make.sh        # bin/data.v32
$ python3 .../V32BASIC/tests/mkcart.py --blank-card card.memc                    # una tarjeta de memoria vacía
$ v32sim -M card.memc bin/data.v32
```

| Archivo | Qué es |
|---|---|
| `data.bas` | dos laberintos que se recorren con la cruceta; el mejor tiempo de cada uno se guarda en la tarjeta de memoria |
| `mazes.bi` | los laberintos, como `DATA` bajo una etiqueta cada uno; `data.bas` lo incluye con `'$INCLUDE` |

Limpia con `rm -rf bin obj Make.sh Make.bat card.memc`.
