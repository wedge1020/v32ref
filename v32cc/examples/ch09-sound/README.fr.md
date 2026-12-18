[English](README.md) | [Español](README.es.md) | **Français**

# ch09-sound : les programmes du chapitre 9

Complément du [chapitre 9, Le son](../../09-sound.fr.md).

```sh
$ python3 make_assets.py                                                    # assets/*.wav
$ v32cc soundtest.c -o obj/soundtest.asm --rom-xml obj/soundtest.xml && ./Make.sh   # bin/soundtest.v32
$ v32orun --bios StandardBios.v32 --cart bin/soundtest.v32 -f 400 -s        # les écritures sur les ports du SPU
```

| Fichier | Ce qu'il montre |
|---|---|
| `make_assets.py` | écrit les quatre fichiers WAV : un bip, une explosion (bruit), un saut (balayage de fréquence) et une courte phrase musicale en boucle |
| `sounds.h` | les indications `#sound`, dans un seul en-tête |
| `sfx.h` | le gestionnaire de sons : une table d'effets, `sfx_play`, la musique avec début de boucle et fondus |
| `hud.h` | des utilitaires de texte et la ligne des états des 16 canaux |
| `beep.c` | le plus petit programme : A joue un bip, la valeur de retour de `play_sound` |
| `channels.c` | ce que fait `play_sound` quand il n'y a plus de canaux libres |
| `held.c` | le bogue qui consiste à jouer le son à chaque trame d'un appui, à côté de la correction |
| `soundtest.c` | la cartouche de test du son (utilise `pad.h` de [ch08-input](../ch08-input/)) |
| `manager.c` | `sfx.h` à l'œuvre : des effets sur leurs canaux, une musique qui apparaît et disparaît en fondu entre les scènes |
| `synth/` | V32SYNTH : `tune.tone` joué sous forme de notes (`#tone`) et sous forme de VSND enregistré produit par `MEDIAtoVIRCON`, au choix avec A ; compilez avec `make` dans ce dossier |

Nettoyez avec `rm -rf bin obj Make.sh Make.bat` (dans `synth/`, `make clean`).
