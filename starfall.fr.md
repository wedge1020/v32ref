[English](starfall.md) | [Español](starfall.es.md) | **Français**

# Starfall : le scroller que construit chaque série

Les tutoriels de scroller des séries v32ref ([v32cxx](v32cxx/15-tutorial-scroller.fr.md),
[v32lua](v32lua/12-tutorial-scroller.fr.md), [v32cc](v32cc/12-tutorial-scroller.fr.md),
[V32BASIC](V32BASIC/12-tutorial-scroller.fr.md), [v32csharp](v32csharp/14-tutorial-scroller.fr.md) et [v32as](v32as/13-tutorial-scroller.fr.md)) sont écrits dans des langages différents et dans le style que chaque langage
suggère : classes, tableaux parallèles, structures de tableaux, tableaux d'enregistrements, réserves (pools) disposées à la main. Ils sont censés être **le même
jeu**. Cette page est le contrat qu'ils doivent respecter : les nombres, les règles et les écrans. Si vous pouvez
distinguer deux versions en y jouant, l'une d'elles a un bogue, et cette page dit laquelle.

L'implémentation de référence est celle en C++, [`v32cxx/examples/scroller`](v32cxx/examples/scroller/).
Si cette page et ce code venaient à se contredire, c'est le code qui a raison et cette page qui a tort.

> [!NOTE]
> Tout ce qui suit est exprimé en **pixels du monde** et en **trames** (60 par seconde), avec l'origine en haut à gauche,
> x vers la droite et y vers le bas. La position d'un objet est son **centre** ; le point d'ancrage (hotspot) d'un sprite est aussi son
> centre. Les nombres de trames sont « par trame » sauf mention contraire.

## Sommaire

- [Ressources partagées](#ressources-partagées)
- [Écrans](#écrans)
- [Le monde](#le-monde)
- [Le joueur](#le-joueur)
- [Ennemis](#ennemis)
- [Collisions et dégâts](#collisions-et-dégâts)
- [Vagues](#vagues)
- [Ordre du jeu au sein d'une trame](#ordre-du-jeu-au-sein-dune-trame)
- [Son et musique](#son-et-musique)
- [L'affichage tête haute](#laffichage-tête-haute)
- [Une liste de contrôle de parité](#une-liste-de-contrôle-de-parité)

## Ressources partagées

Toutes les versions utilisent **les mêmes fichiers graphiques et sonores**, produits par la même logique `make_assets.py` que la version
C++, de sorte qu'elles se ressemblent à l'œil et à l'oreille par construction :

| Fichier | Ce que c'est |
|---|---|
| `sheet.png` | 18 régions : 3 tuiles de terrain (herbe 1, terre 2, roche 3), le vaisseau (3 images, 4-6), le drone (2 images, 7-8), le tank (2 images, 9-10), le tir du joueur (11), le tir ennemi (12), l'explosion (5 images, 13-17), l'icône de vie (18) |
| `backdrop.png` | deux régions : les étoiles (1, 640 x 360) et les montagnes (2, 640 x 140) |
| `theme.wav` | la boucle musicale |
| `shoot.wav`, `boom.wav`, `hurt.wav`, `clear.wav` | les effets sonores |
| terrain 1 et 2 | deux cartes de 9 lignes x 100 colonnes de tuiles de 40 x 40 : `.` vide, `=` herbe, `#` terre, `R` roche |

Les rectangles et points d'ancrage des régions se trouvent dans
[`v32cxx/examples/scroller/assets/layout.hpp`](v32cxx/examples/scroller/assets/layout.hpp). Le point d'ancrage de chaque sprite
est son centre. Celui des tuiles de terrain est leur coin supérieur gauche.

## Écrans

```mermaid
stateDiagram-v2
    [*] --> Title
    Title --> Play1: START ou A
    Play1 --> Play2: niveau terminé
    Play2 --> End: niveau terminé (YOU WIN)
    Play1 --> End: dernière vie perdue (GAME OVER)
    Play2 --> End: dernière vie perdue (GAME OVER)
    End --> Title: START
    Play1 --> Play1: START met en pause et reprend
    Play2 --> Play2: START met en pause et reprend
```

**Titre.** Les étoiles et les montagnes défilent lentement (vitesse de caméra 1.0). `STARFALL` en jaune à l'échelle 4,
centré, haut à y = 110. `D-PAD: FLY    A: FIRE    START: PAUSE` en blanc à l'échelle 1, centré, y = 200
(quatre espaces entre les groupes). `PRESS START` en blanc à l'échelle 1, centré, y = 260, affiché tant que
`(frame / 30) % 2 == 0` (il clignote deux fois par seconde). START ou A lance le niveau 1 avec un score de 0 et 3 vies.

**Jeu.** Le niveau, décrit plus bas. START met en pause : le jeu se fige (rien ne bouge, rien n'est dessiné autrement)
et la musique se met en pause ; un nouvel appui sur START reprend les deux.

**Fin.** `YOU WIN` ou `GAME OVER` en jaune à l'échelle 3, centré, y = 110. `SCORE` en blanc à l'échelle 1,
centré, y = 190. Le score sur six chiffres complétés par des zéros à x = 290, y = 215. `PRESS START` en blanc à l'échelle 1,
centré, y = 280 (sans clignoter). START ramène à l'écran titre.

Le texte utilise la police du BIOS (glyphes de 10 x 20 pixels à l'échelle 1 ; l'échelle n multiplie les deux). « Jaune » est le
`color_yellow` de l'en-tête d'origine, `0xFF00FFFF` (l'ordre `0xAABBGGRR` : rouge et vert au maximum, bleu à zéro).

## Le monde

- La carte fait 100 colonnes de 40 pixels : **4000 pixels** de large, et 9 lignes : 360 pixels de haut. Il n'y a pas de défilement
  vertical.
- La caméra est le x, dans le monde, du bord gauche de l'écran. Elle démarre à 0 et se déplace vers la droite de la
  **vitesse de défilement** du niveau à chaque trame : **1.5** au niveau 1 (« SECTOR 1 ») et **2.0** au niveau 2 (« SECTOR 2 »). Elle
  s'arrête à `4000 - 640 = 3360`.
- **Couches d'arrière-plan**, dessinées en premier, du fond vers l'avant : les étoiles (région 1, haut à y = 0, se déplacent à **0.1** de la
  caméra) et les montagnes (région 2, haut à y = 220, se déplacent à **0.35** de la caméra). Chacune fait 640 de large et
  se répète : dessinée à `-offset` et, lorsque `offset > 0`, de nouveau à `640 - offset`, où
  `offset = (int)(camera * factor) % 640`.
- **Le sol** : seulement les tuiles des colonnes à l'écran ; les tuiles vides sont sautées.
  `first = (int)camera / 40`, `last = first + 16`, borné à la dernière colonne.
- **solid(x, y)** : la tuile à la colonne `(int)x / 40`, ligne `(int)y / 40` n'est pas `.` ; hors de la carte, rien n'est
  solide.
- **ground_top(column)** : `row * 40` pour la première ligne, en partant du haut, dont la tuile dans cette colonne est de l'herbe
  (`=`) ; `360` lorsque la colonne n'a pas d'herbe.
- Le niveau est **terminé** lorsque la caméra atteint 3360. À cette trame, la caméra y est bornée, le son
  de fin de niveau est joué et un minuteur de 180 trames démarre ; quand il arrive à terme, le niveau suivant (ou l'écran de fin) commence.
  L'apparition des ennemis et le jeu continuent pendant ce temps.

## Le joueur

| | |
|---|---|
| Départ | centre en (camera + 100, 180) ; au début d'un niveau et après chaque coup reçu |
| Déplacement | à chaque trame `x += scroll + dx * 3`, `y += dy * 3`, où dx et dy valent -1, 0 ou 1 selon la croix directionnelle. Le vaisseau suit la caméra et se déplace par-dessus |
| Limites | `x` dans `[camera + 24, camera + 616]`, `y` dans `[20, 340]` |
| Boîte de collision | demi-taille 18 x 9 |
| Sprite | les 3 images de flamme du vaisseau, 4 trames chacune, en boucle |
| Tir | tant que A est maintenu et que le temps de recharge est à 0 : un tir en (x + 24, y), recharge à 7, son de tir |
| Protection | 120 trames après chaque apparition. Tant que `protection > 0`, elle est d'abord décrémentée, et le vaisseau n'est dessiné que lorsque `(protection / 4) % 2 == 0` (il clignote) ; à 0 il est toujours dessiné |
| Vies | 3. Le score et les vies sont conservés du niveau 1 au niveau 2 |

**Les tirs** avancent de `7 + scroll` par trame (ils vont donc plus vite que l'écran), ont une demi-taille de 6 x 2, et disparaissent lorsque
`x > camera + 640 + 20` ou lorsque leur centre est dans une tuile solide. Au plus **24** sont actifs.

## Ennemis

Tous sont dessinés avec leur sprite centré sur `(x - camera, y)`, et seulement lorsque
`x + half + 4 > camera and x - half - 4 < camera + 640`. Lorsqu'un ennemi est touché, il prend une **teinte rouge**
(`0xFF6060FF`) pendant 4 trames.

| | Drone | Tank |
|---|---|---|
| Réserve | 12 | 6 |
| Points de vie | 2 | 5 |
| Score | 100 | 250 |
| Demi-taille | 13 x 12 | 19 x 15 |
| Mouvement | `x -= 1.2` par trame ; `y = base_y + 32 * sin(phase)`, où `phase` démarre à `spawn_x * 0.02` et augmente de 0.07 à chaque trame **avant** d'être utilisée | `x -= 0.4` par trame ; **`y = ground_top((int)x / 40) - 15` à chaque trame**, de sorte qu'il se tient sur le sol et en suit le relief |
| Animation | 2 images, 12 trames chacune | 2 images, 10 trames chacune |
| Sortie | disparaît sans bruit lorsque `x < camera - 40` | disparaît sans bruit lorsque `x < camera - 60` |
| Tire | non | `reload` démarre à 60 ; décompte jusqu'à 0 ; puis, si le vaisseau est vivant, que `tank.x - ship.x > 100` et que le tank est à l'écran (`camera < x < camera + 640`), il lance un **tir ennemi** depuis `(x, y - 14)` visant le vaisseau et fixe `reload = 100` |

Le **y d'un tank dans la table des vagues est ignoré** : un tank est toujours au sol.

**Tirs ennemis** : réserve de 12, demi-taille 4 x 4, vitesse = le vecteur unitaire vers le vaisseau au moment du
tir multiplié par **2.5** (pixels du monde par trame), sans gravité. Ils disparaissent hors de l'écran (si `camera - 8 < x <
camera + 640 + 8` est faux), lorsque `y < 0` ou `y > 360`, ou dans une tuile solide.

**Explosions** : réserve de 12, 5 images de 4 tics (20 trames), puis l'emplacement est libéré.

## Collisions et dégâts

Deux boîtes se chevauchent lorsque `|dx| < half_w_a + half_w_b` et `|dy| < half_h_a + half_h_b`.

| Paire | Résultat |
|---|---|
| Vaisseau contre terrain | le vaisseau est touché lorsque l'un de ces points est solide : `(x+18, y)`, `(x-18, y-8)`, `(x-18, y+8)`, `(x, y+11)`, `(x, y-11)` |
| Tir contre drone, tir contre tank | l'ennemi subit 1 point de dégât, le tir disparaît, et un tir touche au plus un ennemi (le premier trouvé, les drones avant les tanks) |
| Vaisseau contre drone, tank, tir ennemi | l'autre objet subit 5 points de dégât (il meurt donc), et le vaisseau est touché ; la vérification se fait en trois passes séparées (drones, puis tanks, puis tirs ennemis), et chaque passe s'arrête au premier objet qui chevauche, donc une trame peut détruire au plus un objet de chaque sorte. L'ennemi est détruit même quand le vaisseau est protégé (seule la perte de vie est évitée), et toute l'étape est sautée lorsque le vaisseau est mort |

Un ennemi qui tombe à 0 point de vie meurt aussitôt : une explosion à sa position (avec le son d'explosion) et son
score est ajouté. Un tir ennemi qui subit des dégâts disparaît simplement.

**Le vaisseau est touché** (et rien ne se passe s'il est protégé ou déjà mort) : une explosion sur le vaisseau, le
son de dégât, une vie en moins. S'il ne reste plus de vies, le vaisseau disparaît, le niveau est **perdu**, et au bout de 150 trames
l'écran de fin affiche `GAME OVER`. Sinon il réapparaît en (camera + 100, 180), protégé pendant 120 trames.

## Vagues

Un niveau se compose de sa carte, de sa vitesse de défilement et d'une liste de vagues triée par x. Une vague est
`(x, kind, count, y, gap)` : lorsque le **bord droit de l'écran plus 60** atteint `x`
(`camera + 640 + 60 >= x`), on lance `count` ennemis de cette sorte, le premier au x du monde = `x`, les suivants
`gap` pixels plus à droite, tous à la hauteur `y` (les tanks l'ignorent). Lorsqu'une réserve n'a plus d'emplacement libre, le reste de
la vague est sauté. Plusieurs vagues peuvent être lancées dans une même trame.

**Niveau 1** (SECTOR 1, défilement 1.5) :

| x | sorte | nombre | y | écart |
|---|---|---|---|---|
| 700 | drone | 4 | 150 | 50 |
| 1000 | drone | 3 | 120 | 60 |
| 1150 | tank | 1 | - | - |
| 1400 | drone | 5 | 180 | 45 |
| 1700 | tank | 1 | - | - |
| 1800 | drone | 4 | 130 | 55 |
| 2050 | drone | 4 | 200 | 55 |
| 2250 | tank | 2 | - | 140 |
| 2600 | drone | 6 | 150 | 40 |
| 2900 | tank | 1 | - | - |
| 3050 | drone | 5 | 120 | 45 |
| 3200 | drone | 5 | 200 | 45 |
| 3400 | tank | 2 | - | 160 |

**Niveau 2** (SECTOR 2, défilement 2.0) :

| x | sorte | nombre | y | écart |
|---|---|---|---|---|
| 700 | drone | 5 | 140 | 40 |
| 900 | tank | 2 | - | 120 |
| 1100 | drone | 6 | 190 | 35 |
| 1350 | drone | 6 | 120 | 35 |
| 1500 | tank | 2 | - | 100 |
| 1800 | drone | 7 | 160 | 35 |
| 2000 | tank | 3 | - | 100 |
| 2300 | drone | 6 | 130 | 40 |
| 2300 | drone | 6 | 200 | 40 |
| 2700 | tank | 3 | - | 110 |
| 2900 | drone | 8 | 160 | 30 |
| 3150 | drone | 6 | 120 | 35 |
| 3300 | drone | 6 | 210 | 35 |
| 3450 | tank | 3 | - | 120 |

## Ordre du jeu au sein d'une trame

1. Lire les manettes.
2. `update` de la scène de jeu : si START a été appuyé, basculer la pause ; en pause, s'arrêter ici.
3. Si le niveau est terminé ou perdu, faire avancer son minuteur. Déplacer la caméra (ou, à la fin, la borner, et lancer une seule fois le
   minuteur et le son de fin de niveau).
4. Lancer les vagues dont le moment est venu.
5. Mettre à jour le vaisseau (s'il est vivant), puis les tanks, les drones, les tirs, les tirs ennemis et les explosions, dans cet ordre.
6. Collisions : vaisseau contre terrain ; tirs contre drones ; tirs contre tanks ; puis, si le vaisseau est vivant, vaisseau contre drones,
   tanks et tirs ennemis.
7. Lorsque le minuteur de fin est écoulé, changer d'écran.
8. Effacer l'écran en noir et dessiner : étoiles, montagnes, sol, tanks, drones, tirs, tirs ennemis,
   explosions, le vaisseau (s'il est vivant), l'affichage tête haute (HUD).

## Son et musique

- La musique est `theme.wav`, en boucle, sur son propre canal au volume **0.7**. Elle **repart du début
  à chaque début de niveau**, s'arrête à la fin d'un niveau, se met en pause avec le jeu et reprend là où elle en était.
- Effets : tir **0.35**, explosion **0.6**, dégât **0.8**, fin de niveau **0.7** (1.0 correspond au volume enregistré). Un effet prend
  un canal d'effets libre et est abandonné lorsque tous sont occupés.
- Les écrans titre et de fin sont silencieux.

## L'affichage tête haute

Texte blanc à l'échelle 1, par-dessus l'action : `SCORE` en (10, 6) ; le score sur six chiffres complétés par des zéros en
(70, 6) ; une **icône de vie** (région 18, centrée) par vie restante à x = `300 + 26 * i`, y = 16 ; le
nom du niveau (`SECTOR 1`, `SECTOR 2`) aligné à droite pour se terminer à x = 630, y = 6.

## Une liste de contrôle de parité

Lorsque vous écrivez ou modifiez une version, jouez le premier niveau et vérifiez que :

- [ ] Les tanks **se tiennent sur le sol**, suivent les pentes et vous tirent dessus quand vous êtes à plus de 100 pixels
      devant eux.
- [ ] Les drones ondulent selon une sinusoïde de 32 pixels, chacun décalé par rapport à ses voisins.
- [ ] La musique démarre avec le niveau et se met en pause avec START.
- [ ] Un tir tue un drone en 2 coups et un tank en 5 ; une collision les tue d'un coup.
- [ ] Les coups reçus produisent un éclair rouge ; votre vaisseau clignote pendant deux secondes après un coup.
- [ ] La caméra s'arrête au bout de la carte, le son de fin de niveau est joué, et trois secondes plus tard le niveau 2
      commence avec votre score et vos vies (après le niveau 2 : `YOU WIN`).
- [ ] Les deux niveaux utilisent les mêmes graphismes ; le niveau 2 est plus rapide et plus chargé.

---

[Présentation de v32ref](README.fr.md) · les séries de tutoriels : [v32as](v32as/README.fr.md), [v32cc](v32cc/README.fr.md), [v32cxx](v32cxx/README.fr.md), [v32csharp](v32csharp/README.fr.md), [v32lua](v32lua/README.fr.md), [V32BASIC](V32BASIC/README.fr.md), [v32sim](v32sim/README.fr.md)
