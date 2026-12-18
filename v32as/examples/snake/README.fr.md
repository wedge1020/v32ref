[English](README.md) | [Español](README.es.md) | **Français**

# Snake (v32as)

Le programme du [chapitre 12](../../12-tutorial-snake.fr.md).

| Fichier | Contenu |
|---|---|
| `snake.asm` | le jeu terminé |
| `steps/step1.asm` .. `steps/step7.asm` | les programmes intermédiaires du chapitre ; chacun se compile et s'exécute (l'étape 8 est `snake.asm`) |
| `make_assets.py` | écrit `assets/snake.png` (Python 3, bibliothèque standard uniquement) |
| `assets/snake.png` | la planche de sprites : 7 tuiles de 20 x 20 pixels sur une ligne |

Compilez et lancez (depuis ce dossier, ou depuis `steps/` pour une étape) :

```sh
v32as --build-scripts -o obj/snake.vbin snake.asm
./Make.sh
v32sim -B StandardBios.v32 bin/snake.v32
```

La croix directionnelle dirige, START lance la partie. Le meilleur score est conservé sur la carte mémoire : donnez-en une à v32sim
avec `-M card.bin` (créez-en une vierge avec `python3 ../ch14-data/make_card.py card.bin`).
Exécuté dans v32sim avec des entrées scriptées (`--input`).
