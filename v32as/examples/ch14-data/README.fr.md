[English](README.md) | [Español](README.es.md) | **Français**

# Exemples du chapitre 14 : données, cartes de tuiles et sauvegardes

Les programmes du [chapitre 14](../../14-data-tilemaps-and-saves.fr.md). Exécutés dans v32sim (avec
des entrées scriptées). Compilez n'importe lequel depuis ce dossier :

```sh
v32as --build-scripts -o obj/NAME.vbin NAME.asm
./Make.sh
v32sim -B StandardBios.v32 bin/NAME.v32
```

| Programme | Section | Ce qu'il montre |
|---|---|---|
| `tables.asm` | Des tables en ROM | des enregistrements avec `integer`/`float`/`pointer`/`string`, une table de pointeurs |
| `regions.asm` | Des tables en ROM | une table de régions lue par une boucle |
| `datafile.asm` | Des fichiers binaires avec datafile | `assets/scores.bin` (entiers et flottants) |
| `sine.asm` | Des tables générées | `%rep` + `%eval` : une table de sinus, des carrés, une courbe d'accélération (*easing*) |
| `tilemap.asm` | Cartes de tuiles | se déplacer sur une carte en ROM, caméra, élimination de ce qui est hors champ (*culling*), collision avec les tuiles |
| `tiled.asm` | Une carte faite avec Tiled | `%tilemap` : deux calques de `assets/level.tmx`, dessinés et avec collision (demande v32as `20261224-dev` ou plus récent) |
| `flowers.asm`, `copycost.asm` | Copier en RAM | la carte copiée avec `movs` et modifiée ; ce que coûte une copie |
| `savecard.asm` | La carte mémoire | signature, version, somme de contrôle ; `make_card.py` crée des fichiers de carte |

Partagés par les trois programmes de carte de tuiles : `maplib.inc` (noms, variables en RAM) et `maplib.asm`
(routines). `make_assets.py` écrit tout ce qui se trouve dans `assets/` (Python 3, bibliothèque standard
uniquement) ; les fichiers générés sont versionnés dans le dépôt. `assets/level.tmx`, la carte de `tiled.asm`, n'en fait pas partie : modifiez-la dans un éditeur de cartes.

## Le format de carte de tuiles

C'est le format que définit le chapitre et que lit le scroller du chapitre 13.

* Une carte de tuiles est un **fichier binaire** inclus avec `datafile` : des **mots de 32 bits petit-boutistes**
  (*little-endian*), sans en-tête ni remplissage. Sa taille en octets est `4 * width * height`.
* Les mots sont **rangés ligne par ligne** : la ligne 0 (en haut) de gauche à droite, puis la ligne 1, et ainsi de suite.
  Le mot de la colonne `x`, ligne `y`, est le mot numéro `y * width + x`.
* Un mot par tuile : **0 signifie vide** (ne rien dessiner), et **n > 0 signifie « dessiner la région n »** de
  la texture des tuiles. La région 0 n'est donc jamais dessinée ; laissez la case 0 de la planche de tuiles inutilisée.
* Le fichier ne contient pas sa propre taille. Placez `%define MAP_W` / `%define MAP_H` juste à côté de la
  ligne `datafile` et gardez-les en accord avec le script qui a écrit le fichier.
* Dans le programme, la carte de tuiles est une donnée ordinaire en ROM : `_map:` suivi de la ligne `datafile`.
  La tuile en (x, y) se trouve à l'adresse `_map + y * MAP_W + x`. Pour modifier une carte, copiez-la d'abord en RAM avec
  `movs`.
* `make_assets.py` l'écrit à partir d'une liste de chaînes et d'une légende (`.` 0, `#` 1, ...).
