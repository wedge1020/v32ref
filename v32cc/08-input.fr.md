[English](08-input.md) | [Español](08-input.es.md) | **Français**

# 8. Les entrées

Une manette Vircon32, c'est onze commandes (les quatre directions de la croix directionnelle, START, A, B, X, Y, L et R), et la console en accepte quatre. Le matériel ne dit pas « un bouton a été enfoncé » ; il dit **depuis combien de trames une commande est dans son état actuel**, et tout ce dont un jeu a besoin par ailleurs (maintenu, tout juste enfoncé, tout juste relâché, répétition automatique) est de l'arithmétique sur ce seul nombre. Ce chapitre montre ce que renvoie une lecture, avec des valeurs réelles, en tire les tests qu'utilise chaque jeu, gère la croix directionnelle et ses diagonales, rassemble les entrées d'une trame dans une structure, construit un menu avec répétition automatique, utilise deux (et quatre) manettes, fait face à une manette débranchée, et se termine par une démo complète à deux joueurs avec un menu de pause et un affichage de débogage.

Il vous faut le [chapitre 6](06-game-loop-and-timing.fr.md) (la trame : les entrées sont verrouillées à son début) et, pour la dernière démo, un peu du [chapitre 7](07-graphics.fr.md) (régions, rotation, mélange). Le côté matériel se trouve dans la [référence de l'assembleur](../asmref.fr.md#input). Les programmes se trouvent dans [`examples/ch08-input/`](examples/ch08-input/) ; compilez chacun avec `v32cc NAME.c -o obj/NAME.asm --rom-xml obj/NAME.xml && ./Make.sh`.

## Sommaire

- [Le modèle de la manette](#le-modèle-de-la-manette)
  - [Quatre ports, un seul sélectionné](#quatre-ports-un-seul-sélectionné)
  - [Verrouillé une fois par trame](#verrouillé-une-fois-par-trame)
- [Ce que renvoie une lecture](#ce-que-renvoie-une-lecture)
  - [Une trace de valeurs réelles](#une-trace-de-valeurs-réelles)
  - [Le moniteur](#le-moniteur)
- [Maintenu, enfoncé, relâché](#maintenu-enfoncé-relâché)
  - [Pourquoi le matériel vous le donne gratuitement](#pourquoi-le-matériel-vous-le-donne-gratuitement)
- [La croix directionnelle](#la-croix-directionnelle)
  - [Diagonales et normalisation](#diagonales-et-normalisation)
- [Une structure d'entrées, lue une fois par trame](#une-structure-dentrées-lue-une-fois-par-trame)
- [Répétition automatique et menu](#répétition-automatique-et-menu)
- [Plusieurs manettes](#plusieurs-manettes)
  - [Entrées scriptées sur n'importe quel port](#entrées-scriptées-sur-nimporte-quel-port)
  - [Connectée et déconnectée](#connectée-et-déconnectée)
- [Une démo complète : deux vaisseaux et un menu de pause](#une-démo-complète--deux-vaisseaux-et-un-menu-de-pause)
  - [L'affichage de débogage](#laffichage-de-débogage)
- [Erreurs courantes](#erreurs-courantes)
- [Résumé](#résumé)

## Le modèle de la manette

```mermaid
flowchart LR
    subgraph host [côté joueur]
        K[clavier, manettes]
    end
    subgraph console [la console]
        L["verrou<br/>(début de trame)"]
        subgraph ports [4 ports de manette]
            P0[port 0]
            P1[port 1]
            P2[port 2]
            P3[port 3]
        end
        SEL["INP_SelectedGamepad"]
    end
    K --> L --> ports
    ports --> SEL --> R["INP_GamepadLeft ... ButtonR<br/>INP_GamepadConnected"]
    R --> CPU[votre programme]
```

### Quatre ports, un seul sélectionné

La console a **quatre ports de manette** (numérotés de 0 à 3), et chaque manette a **onze commandes numériques** : Left, Right, Up, Down, START, A, B, X, Y, L, R. Numérique signifie qu'une commande est enfoncée ou relâchée ; il n'y a ni sticks analogiques ni sensibilité à la pression. La bibliothèque C les expose dans `input.h` ([`inc/vircon32/input.h`](https://github.com/wedge1020/v32cc/blob/main/inc/vircon32/input.h)) ainsi :

| Fonction | Ce qu'elle fait |
|---|---|
| `select_gamepad( id )` | choisit le port (0-3) que lisent les fonctions ci-dessous |
| `get_selected_gamepad()` | le port choisi actuellement |
| `gamepad_is_connected()` | `1` si une manette est branchée sur le port sélectionné, sinon `0` (un simple oui ou non) |
| `gamepad_left()`, `gamepad_right()`, `gamepad_up()`, `gamepad_down()` | les quatre directions |
| `gamepad_button_start()`, `_a()`, `_b()`, `_x()`, `_y()`, `_l()`, `_r()` | les sept boutons |
| `gamepad_direction( &dx, &dy )` | la croix directionnelle sous forme de deux entiers, chacun -1, 0 ou 1 |
| `gamepad_direction_normalized( &dx, &dy )` | la croix directionnelle sous forme de deux flottants dont le vecteur a une longueur de 1, diagonales comprises |

Il n'y a **aucune fonction qui prend un port** : la console a un seul jeu de registres d'entrée (`INP_GamepadLeft` et ses voisins) et ils montrent toujours la manette **sélectionnée**. Chaque fonction ci-dessus est une instruction `in` sur l'un de ces ports (par exemple `gamepad_button_a()` est `in R0, INP_GamepadButtonA`). Sélectionner un numéro hors de 0-3 est ignoré, et le port 0 est sélectionné au démarrage de la console. [`ports.c`](examples/ch08-input/ports.c) affiche les quatre ports ; c'est le programme de [la section sur plusieurs manettes](#plusieurs-manettes).

### Verrouillé une fois par trame

La manette n'est **pas** lue en direct. Au début de chaque trame, la console copie l'état de chaque commande dans les registres que lit votre programme, et il ne bouge plus jusqu'à la trame suivante ([chapitre 6](06-game-loop-and-timing.fr.md#le-modèle-de-la-trame)). Lire une commande deux fois dans une trame renvoie la même valeur, et un bouton enfoncé au milieu d'une trame apparaît au début de la suivante. C'est pourquoi les entrées peuvent être lues au milieu d'une trame (elles ne peuvent pas entrer en concurrence avec le joueur), et pourquoi [une structure d'entrées](#une-structure-dentrées-lue-une-fois-par-trame) est une question de structure du code, pas de capture des changements.

## Ce que renvoie une lecture

Chaque direction et chaque bouton renvoie un **nombre de trames signé**, jamais simplement 0 ou 1 :

| Valeur | Signification |
|---|---|
| `N > 0` | **enfoncé**, depuis `N` trames. `1` est la trame où il s'est enfoncé |
| `N < 0` | **non enfoncé**, depuis `-N` trames. `-1` est la trame où il a été relâché |
| `-3600` | une commande que personne n'a touchée (les compteurs s'arrêtent à 3600 dans les deux sens : une minute) |

Un compteur ne vaut jamais exactement 0 sur cette console (la première trame d'un appui lit 1, la première trame d'un relâchement lit -1), mais un programme doit traiter « 0 ou moins » comme non enfoncé, comme le dit la référence du matériel. `gamepad_is_connected()` est l'exception : c'est un simple 0 ou 1.

### Une trace de valeurs réelles

[`trace.c`](examples/ch08-input/trace.c) lit `gamepad_button_a()` et `gamepad_left()` une fois à chacune de 60 trames, les stocke dans deux tableaux, puis affiche les tableaux. Le cœur n'est que ceci :

```c
    // lire les commandes une fois à chaque trame
    while( i < FRAMES )
    {
        a_log[ i ] = gamepad_button_a();
        left_log[ i ] = gamepad_left();
        i++;
        end_frame();
    }
```

Il tourne avec un script qui enfonce et relâche les commandes (la [syntaxe des scripts](#entrées-scriptées-sur-nimporte-quel-port) se trouve plus bas) : A s'enfonce à la trame 5 du programme, se relâche quatre trames plus tard, et est de nouveau tapé à la trame 18 ; Left s'enfonce avec A et reste enfoncé.

```text
# trace.script
0 connect 0 1
255 press 0 a
255 press 0 left
259 release 0 a
268 tap 0 a
```

![Le journal : les trames 0 à 4 lisent -3600 pour les deux commandes ; à partir de la trame 5, A lit 1, 2, 3, 4, puis -1, -2, ... et Left continue de compter ; A vaut 1 à la trame 18 et -1 à la trame 19](images/ch08-trace.png)

Les mêmes nombres sous forme de tableau (la première trame de la cartouche est la trame 0 ; la trame de la console est 250 plus haut, donc les scripts indiquent 255 pour la trame 5) :

| Trame | 0 à 4 | 5 | 6 | 7 | 8 | 9 | 10 | ... | 17 | 18 | 19 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| `gamepad_button_a()` | -3600 | **1** | 2 | 3 | 4 | **-1** | -2 | ... | -9 | **1** | **-1** |
| `gamepad_left()` | -3600 | **1** | 2 | 3 | 4 | 5 | 6 | ... | 13 | 14 | 15 |

Trois choses à y lire. Un appui qui dure quatre trames montre quatre valeurs positives, de `1` à `4`, puis **la trame suivante lit -1** : le relâchement est aussi visible que l'appui, pendant exactement une trame. Une tape qui dure une seule trame lit `1` puis `-1` à la suivante. Et une commande qui reste enfoncée continue de compter.

### Le moniteur

[`monitor.c`](examples/ch08-input/monitor.c) est le premier programme à écrire pour tout nouveau schéma d'entrées : il montre le compteur brut de chaque commande de la manette 0 à chaque trame.

```c
        select_gamepad( 0 );
        print_at( 40, 16, "GAMEPAD 0" );
        print_at( 200, 16, gamepad_is_connected() ? "connected" : "NOT CONNECTED" );

        show( 0,  "LEFT   ", gamepad_left() );
        show( 1,  "RIGHT  ", gamepad_right() );
        // ... les neuf autres commandes de la même façon
        show( 10, "R      ", gamepad_button_r() );
```

![Le moniteur 30 trames après l'appui sur A : A lit 31, Right 21, START -15 (il a été tapé), tout le reste -3600](images/ch08-monitor.png)

Sur l'image, A s'est enfoncé 30 trames plus tôt, Right 20 trames plus tôt, et START a été tapé 15 trames plus tôt. Enfoncez et relâchez un bouton sur une vraie manette et regardez le nombre augmenter, passer à -1 pendant une trame, puis descendre.

## Maintenu, enfoncé, relâché

Avec les compteurs, les trois questions que pose un jeu sont de simples comparaisons :

| Question | Test | Vrai... |
|---|---|---|
| Est-il enfoncé ? (**maintenu**) | `count > 0` | à chaque trame où il est enfoncé |
| Vient-il de s'enfoncer ? (**tout juste enfoncé**) | `count == 1` | à une trame par appui |
| Vient-il de se relâcher ? (**tout juste relâché**) | `count == -1` | à une trame par relâchement |

Utilisez *maintenu* pour ce qui se passe en continu (se déplacer, charger, accélérer) et *tout juste enfoncé* pour ce qui se passe une fois par appui (tirer un seul coup, choisir une entrée de menu, mettre en pause). [`edges.c`](examples/ch08-input/edges.c) compte les trois pour le bouton A, et mesure aussi la durée de chaque appui, puisque le compteur juste avant le `-1` est la durée du maintien :

```c
    previous = count;
    count = gamepad_button_a();

    if( count > 0 )
        frames_held++;

    if( count == 1 )
        presses++;

    if( count == -1 )
    {
        releases++;
        last_hold = previous;       // à la trame du relâchement, le compteur précédent est la durée du maintien
    }
```

![À la trame où A est relâché : compteur -1, maintenu non, enfoncé non, relâché OUI ; 7 trames enfoncé, 1 appui, 1 relâchement, le dernier maintien a duré 7 trames](images/ch08-edges.png)

A a été maintenu pendant 7 trames : `frames with A down` vaut 7, mais `presses` vaut 1. Cette différence est le bogue d'entrée le plus courant, traité dans [les erreurs](#erreurs-courantes).

### Pourquoi le matériel vous le donne gratuitement

Sur beaucoup de systèmes, un jeu doit se souvenir de l'état de la trame précédente pour savoir qu'un bouton *vient* de s'enfoncer : lire le bouton, comparer avec une copie sauvegardée, sauvegarder de nouveau, et le faire pour chaque commande. Ici, la console tient cette comptabilité dans le contrôleur : un compteur qui repart à 1 à un appui et à -1 à un relâchement porte la transition en lui-même, sans état sauvegardé dans votre programme et sans risque de désynchronisation. Il donne aussi quelque chose que la version par détection de transitions ne peut pas donner : **depuis combien de temps** une commande est dans son état, ce dont sont faits la [répétition automatique](#répétition-automatique-et-menu), les tirs chargés et le « maintenez START une seconde pour quitter ».

## La croix directionnelle

Les quatre directions sont quatre commandes, chacune avec son propre compteur. Une croix directionnelle ne peut pas signaler Left et Right (ou Up et Down) ensemble : quand vous enfoncez l'une, son opposée est relâchée sur-le-champ (l'opposée lit -1 pendant que l'autre lit 1), donc un programme n'a jamais à décider de ce que signifie « gauche et droite ». `input.h` enveloppe l'usage courant dans deux fonctions qui lisent l'état *maintenu* des quatre directions (`> 0`, jamais les transitions) :

```c
    int dx, dy;
    select_gamepad( 0 );
    gamepad_direction( &dx, &dy );      // dx vaut -1, 0 ou 1, dy vaut -1, 0 ou 1

    player_x += dx * 3;
    player_y += dy * 3;
```

Le y de l'écran croît vers le bas, donc Up est `dy == -1` et Down est `dy == 1`. Les valeurs sont des entiers, donc `gamepad_direction` convient aux jeux à tuiles et aux menus, et à tout ce qui avance par unités entières. `gamepad_left()` et les trois autres restent disponibles pour quand vous avez besoin des compteurs, comme pour la [répétition automatique](#répétition-automatique-et-menu).

### Diagonales et normalisation

Le vecteur entier `( 1, 1 )` est **1,41 fois plus long** que `( 1, 0 )` : un vaisseau qui se déplace de `dx * speed` et `dy * speed` va plus vite en diagonale, d'un facteur racine de deux. `gamepad_direction_normalized( &fx, &fy )` prend des flottants et, sur une diagonale, multiplie les deux par 0.70710678 (racine de deux sur deux), si bien que la longueur du vecteur vaut 1 dans les huit directions et 0 quand rien n'est enfoncé. [`dpad.c`](examples/ch08-input/dpad.c) déplace deux vaisseaux à 4 pixels par trame avec chaque fonction et laisse une traînée d'un point par trame :

```c
    gamepad_direction( &ix, &iy );                      // chacun dans -1, 0, 1
    gamepad_direction_normalized( &fx, &fy );           // longueur 0 ou 1

    move_ship( &square_ship, ix, iy );
    move_ship( &round_ship, fx, fy );
```

![En haut, vers la droite : les deux vaisseaux avancent de 4 pixels par trame. En bas, droite et bas ensemble : le vaisseau S avance de 5.65685 par trame et le vaisseau N de 4](images/ch08-dpad.png)

La traînée du vaisseau S est plus longue sur la diagonale, et le pas affiché dit pourquoi : 5.65685 pixels par trame contre 4. Utilisez la version normalisée pour un mouvement libre ; gardez la version entière là où une diagonale est une chose différente (une grille, un curseur, un choix entre deux directions). Les valeurs normalisées sont des flottants, donc la position qu'elles déplacent doit aussi être un flottant ([chapitre 5](05-c-on-vircon32.fr.md) sur l'arithmétique flottante) : une position gardée dans un `int` perdrait les fractions et glisserait le long des murs.

## Une structure d'entrées, lue une fois par trame

Lire onze commandes avec onze appels, après avoir pensé à sélectionner le port, est une chose à faire une fois et à un seul endroit. Les programmes de ce chapitre partagent [`pad.h`](examples/ch08-input/pad.h), une petite structure qui est un **instantané** d'une manette :

```c
// une manette : son port, si elle est branchée, et le compteur de trames signé de chaque commande
typedef struct
{
    int port;
    int connected;
    int count[ PAD_CONTROLS ];
} Pad;

// lit toutes les commandes d'une manette (la seule fonction ici qui touche au matériel)
void pad_read( Pad* pad, int port )
{
    select_gamepad( port );             // chaque lecture ci-dessous concerne ce port

    pad->port = port;
    pad->connected = gamepad_is_connected();
    pad->count[ PAD_LEFT ]  = gamepad_left();
    pad->count[ PAD_RIGHT ] = gamepad_right();
    // ... UP, DOWN, START, A, B, X, Y, L
    pad->count[ PAD_R ]     = gamepad_button_r();
}

int pad_held( Pad* pad, int control )     { return pad->count[ control ] > 0; }
int pad_pressed( Pad* pad, int control )  { return pad->count[ control ] == 1; }
int pad_released( Pad* pad, int control ) { return pad->count[ control ] == -1; }
```

`PadControl` est un enum dans l'ordre des ports du matériel (`PAD_LEFT` à `PAD_R`), donc une boucle sur `0 .. PAD_CONTROLS - 1` visite chaque commande, ce que fait un affichage de débogage. La trame prend alors la forme

```mermaid
flowchart LR
    A["mise à jour :<br/>pad_read pour chaque port<br/>(les seules lectures du matériel)"] --> B["décision :<br/>pad_pressed, pad_held,<br/>pad_direction ... sur les structures"] --> C["dessin :<br/>ne lit que l'état du jeu,<br/>jamais la manette"]
```

Pourquoi s'en donner la peine, si le matériel montre déjà les mêmes valeurs toute la trame ([verrouillé](#verrouillé-une-fois-par-trame)) ?

- **Un seul endroit dit quel port.** `select_gamepad` est un état global, et une fonction qui lit « la manette » dépend de celle qui a été sélectionnée en dernier. Avec une structure par joueur, une fonction reçoit le `Pad*` qu'elle doit regarder et ne peut pas lire la mauvaise.
- **Les entrées deviennent des données.** Une structure peut être remplie à partir d'un script, d'un enregistrement ou d'un test plutôt qu'à partir du matériel ; un replay, un mode démo ou une IA qui joue à travers le même `Pad` ne demandent aucun changement du code du jeu.
- **La cohérence est explicite.** Tout ce que décide la trame vient d'une seule copie, donc personne ne peut ajouter plus tard dans la trame une lecture qui verrait autre chose. (Le matériel ne change pas au cours d'une trame, mais un programme qui change aussi le *port sélectionné* au milieu d'une trame y arrive facilement.)
- **Elle garde la boucle du [chapitre 6](06-game-loop-and-timing.fr.md) honnête.** `update` lit et change l'état, `draw` ne fait que le montrer ; avec une structure, lire la manette dans `draw` n'est même pas pratique.

## Répétition automatique et menu

Un menu veut un pas à l'appui, puis, si le joueur continue de maintenir la direction, d'autres pas : d'abord après une pause, puis rapidement. Comme le compteur dit depuis combien de temps la commande est maintenue, c'est de l'arithmétique, sans minuteur propre :

```c
// pour les menus : vrai à la trame de l'appui, puis de nouveau quand la commande est maintenue depuis 'delay'
// trames, puis toutes les 'interval' trames ensuite
int pad_repeat( Pad* pad, int control, int delay, int interval )
{
    int held = pad->count[ control ];

    if( held == 1 )
        return 1;

    return held >= delay && ( held - delay ) % interval == 0;
}
```

Avec un délai de 20 et un intervalle de 4, c'est vrai aux compteurs 1, 20, 24, 28, 32, ... Une commande relâchée a un compteur négatif et ne correspond jamais. [`menu.c`](examples/ch08-input/menu.c) est un menu de réglages : HAUT et BAS déplacent le curseur (en rebouclant aux extrémités), GAUCHE et DROITE changent la valeur sous le curseur dans sa plage, A choisit à la trame où il s'enfonce.

```c
    // HAUT et BAS : le curseur reboucle
    if( pad_repeat( &pad, PAD_DOWN, REPEAT_DELAY, REPEAT_INTERVAL ) )
    {
        cursor = ( cursor + 1 ) % ITEMS;
        moves++;
    }
    if( pad_repeat( &pad, PAD_UP, REPEAT_DELAY, REPEAT_INTERVAL ) )
    {
        cursor = ( cursor + ITEMS - 1 ) % ITEMS;
        moves++;
    }
```

![Le menu avec le curseur sur PLAY après que BAS a été maintenu 20 trames ; le compteur de DOWN lit 20 et 3 déplacements ont eu lieu](images/ch08-menu.png)

Le script tape BAS une fois, puis le maintient pendant 40 trames. Le curseur bouge à la tape, au compteur 20 (l'image : DOWN lit 20 et 3 déplacements ont été comptés : la tape, l'appui qui commence le maintien, et la répétition à 20) puis toutes les 4 trames, et au total le maintien produit 7 déplacements. Maintenir DROITE 35 trames sur SPEED l'a fait passer de 5 à 10, là encore à 1, 20, 24, 28 et 32.

> [!TIP]
> Les valeurs typiques sont un délai de 15 à 30 trames (un quart à une demi-seconde) et un intervalle de 3 à 6. Gardez-les sous forme de constantes nommées : elles font le « ressenti » du menu et sont la première chose à ajuster. La même fonction sert au tir rapide : `pad_repeat( pad, PAD_B, 8, 8 )` tire à l'appui puis toutes les 8 trames, comme le fait [la démo](#une-démo-complète--deux-vaisseaux-et-un-menu-de-pause).

## Plusieurs manettes

[`ports.c`](examples/ch08-input/ports.c) prend un instantané `Pad` par port et les affiche tous :

```c
Pad pads[ PAD_PORTS ];

void update( void )
{
    // un instantané par port, tous pris en haut de la trame
    for( int port = 0; port < PAD_PORTS; port++ )
        pad_read( &pads[ port ], port );
}
```

Deux joueurs, ce sont deux ports, 0 et 1, et la règle qui compte est celle déjà énoncée : **chaque lecture concerne le port sélectionné**. Un code qui lit le A du deuxième joueur avec `gamepad_button_a()` sans `select_gamepad( 1 )` auparavant lit la manette sélectionnée en dernier, généralement celle du joueur 1. `pad_read` sélectionne d'abord, toujours, et un jeu qui lit à travers elle ne peut pas oublier. Le numéro d'un port est un fait matériel, pas un « joueur » : dites une fois, à un seul endroit, que le port 0 est le joueur 1.

### Entrées scriptées sur n'importe quel port

`v32shot` (une capture d'écran de trames choisies d'une cartouche, à partir d'un script) prend une commande par ligne, `<frame> press|release|tap <port> <control>` et `<frame> connect <port> <0|1>`, avec le numéro de trame de la console (la cartouche commence vers 250, après le logo du BIOS). `tap` enfonce une commande et la relâche à la trame suivante. La manette 0 est connectée par défaut ; tout autre port doit être connecté par le script, et un port non connecté **ignore ses commandes** :

```text
# ports.script
0 connect 0 1
0 connect 1 1
270 press 2 a           # ignoré : le port 2 n'est pas connecté
280 press 0 start
290 connect 2 1
300 press 2 a
310 press 1 b
330 connect 1 0         # débranchée
```

```sh
$ v32shot $V32_BIOS bin/ports.v32 ports.script obj/ports 320 340
```

![ports.c à la trame 320 : les ports 0, 1 et 2 connectés ; START lit 41 sur le port 0, B 11 sur le port 1, A 21 sur le port 2 ; l'appui sur le port 2 avant son branchement n'a laissé aucune trace](images/ch08-ports.png)

L'exécution répond aux questions que soulève le modèle. L'appui sur le port 2 avant la trame 290 n'a rien fait (A ne lit 21 qu'à partir de la trame 300). Le port 3 n'a jamais été connecté et lit -3600 tout du long. Et à la trame 330, quand le port 1 est « débranché », son compteur de B n'a pas continué : **une déconnexion remet toutes les commandes du port à -3600**. La dernière ligne de l'écran, `get_selected_gamepad()`, vaut 3 : lire les manettes a laissé la dernière sélectionnée, c'est pourquoi la lecture suivante de quoi que ce soit doit sélectionner de nouveau.

`v32orun -p` ne scripte que la manette 0 (`-p "300:Right=1;330:Right=-1"`) ; utilisez `v32shot` pour deux joueurs.

### Connectée et déconnectée

`gamepad_is_connected()` est le moyen de distinguer un port vide d'une manette que personne ne touche : les deux lisent -3600. Un jeu doit décider de ce que signifie une manette absente, et il y a trois politiques raisonnables :

- **L'ignorer.** Un jeu à un joueur ne lit que le port 0.
- **La traiter comme « ne joue pas ».** Le deuxième vaisseau n'existe que tant que la manette 1 est connectée : sautez sa mise à jour et son dessin, et indiquez-le dans l'interface. [La démo](#une-démo-complète--deux-vaisseaux-et-un-menu-de-pause) fait cela pour une manette qui n'est jamais venue.
- **S'arrêter et attendre.** Une manette qui était connectée et **disparaît** en pleine partie (un câble, une pile, un joueur qui s'en va) ne doit pas laisser un vaisseau voler sur la dernière entrée, et son compteur est déjà tombé à -3600. La démo se met en pause et l'attend. Pour s'en apercevoir, retenez le `connected` de la trame précédente : `was_connected && !connected` est le moment de la perte.

## Une démo complète : deux vaisseaux et un menu de pause

[`ships.c`](examples/ch08-input/ships.c) assemble le tout, sur les textures et les régions du [chapitre 7](07-graphics.fr.md#régions-et-points-dancrage) (le vaisseau, un tir et un bloc étiré en panneaux ; `make_assets.py` écrit le PNG). Deux vaisseaux volent avec deux manettes :

| Commande | Action |
|---|---|
| Croix directionnelle | voler : `pad_direction_normalized`, donc les diagonales sont aussi rapides que les lignes droites ; le vaisseau se tourne vers la dernière direction |
| A | un tir par appui : `pad_pressed` |
| B | maintenir pour le tir rapide : `pad_repeat( pad, PAD_B, 8, 8 )` |
| START | pause (le joueur qui l'a enfoncé possède le menu de pause) |
| Y | afficher ou masquer l'affichage de débogage |

Un tir qui atteint sa cible marque un coup et fait clignoter la cible. L'état est une petite machine, `STATE_PLAY`, `STATE_PAUSED` et `STATE_LOST_PAD` ([chapitre 6](06-game-loop-and-timing.fr.md#une-machine-à-états-pour-le-titre-la-partie-et-le-game-over)), et `update` a quatre étapes. La première est la seule qui touche au matériel, la deuxième surveille une manette qui s'en va :

```c
void update( void )
{
    // 1. lire chaque manette, une fois ; rien en dessous ne touche plus au matériel
    for( int i = 0; i < PLAYERS; i++ )
        pad_read( &players[ i ].pad, i );

    // 2. une manette qui était là il y a une trame et a disparu maintenant arrête le jeu
    if( state != STATE_LOST_PAD )
    {
        for( int i = 0; i < PLAYERS; i++ )
        {
            if( players[ i ].was_connected && !players[ i ].pad.connected )
            {
                state_before_lost = state;
                lost_player = i;
                state = STATE_LOST_PAD;
            }
        }
    }
    // ... was_connected mis à jour, la bascule de débogage, puis la machine à états
```

La machine à états fait jouer, pilote le menu à partir de la manette du joueur qui a mis en pause, ou attend :

```c
        case STATE_PLAY:
            for( int i = 0; i < PLAYERS; i++ )
            {
                if( !players[ i ].pad.connected )
                    continue;               // personne ne pilote ce vaisseau

                if( pad_pressed( &players[ i ].pad, PAD_START ) )
                {
                    menu_owner = i;
                    cursor = MENU_RESUME;
                    state = STATE_PAUSED;
                }
                update_player( &players[ i ] );
            }
            update_shots( &players[ 0 ], &players[ 1 ] );
            update_shots( &players[ 1 ], &players[ 0 ] );
            break;

        case STATE_PAUSED:
            update_menu( &players[ menu_owner ].pad );
            break;

        case STATE_LOST_PAD:
            if( players[ lost_player ].pad.connected )
                state = state_before_lost;      // retour à ce qu'il faisait, la partie ou le menu
            break;
```

`update_player` est l'endroit où les commandes sont utilisées, chacune de la façon qui lui convient :

```c
    float dx, dy;
    pad_direction_normalized( pad, &dx, &dy );

    player->x += dx * SHIP_SPEED;
    player->y += dy * SHIP_SPEED;

    // A : un tir par appui. B : un tir à l'appui, puis toutes les 8 trames tant qu'il est maintenu
    if( pad_pressed( pad, PAD_A ) )
        fire( player );

    if( pad_repeat( pad, PAD_B, 8, 8 ) )
        fire( player );
```

Le script de [`ships.script`](examples/ch08-input/ships.script) fait voler le joueur 1 vers le haut et la droite en tirant, le joueur 2 vers la gauche en maintenant B, puis Y, START et BAS sur la manette 0, et débranche puis rebranche la manette 1 :

![En jeu : le vaisseau cyan a tiré un coup ; l'orange en a tiré cinq, en tir rapide espacé de 8 trames en volant vers la gauche](images/ch08-ships-play.png)

![En pause par le joueur 1 : le curseur sur Debug overlay (déplacé avec BAS), l'affichage montrant les compteurs des deux manettes, le jeu arrêté](images/ch08-ships-pause.png)

![Manette 2 débranchée : le jeu affiche PAD DISCONNECTED, plug in pad 2 ; l'affichage montre pad 2 NOT conn. avec tous les compteurs à -3600, la manette 1 comptant toujours son RIGHT maintenu](images/ch08-ships-lost.png)

Sur la dernière image, le Right de la manette 0 continue de compter (171) alors que rien ne bouge dans le jeu : le *matériel* continue, et c'est le *programme* qui a cessé de l'utiliser. Quand le script rebranche la manette 1 (à la trame 460 de la console), la partie reprend là où elle en était.

### L'affichage de débogage

Quand les entrées « ne marchent pas », la première question est toujours ce qu'on dit au programme. `draw_debug` dans `ships.c` est le moniteur [vu plus haut](#le-moniteur), sous forme de panneau par-dessus le jeu pour les deux manettes : chaque commande sur une ligne, en jaune tant qu'elle est maintenue, avec son compteur, et l'état de connexion en haut. On le bascule avec Y dans n'importe quel état, parce qu'une aide au débogage inaccessible quand le jeu est en pause n'est pas d'une grande utilité. La boucle est la raison d'être de l'enum :

```c
        for( int control = 0; control < PAD_CONTROLS; control++ )
        {
            set_multiply_color( pad->count[ control ] > 0 ? color_yellow : color_gray );
            print_at( x, 190 + control * 15, pad_names[ control ] );
            draw_int( x + 70, 190 + control * 15, "", pad->count[ control ] );
        }
```

## Erreurs courantes

**Tester `> 0` quand vous voulez dire `== 1`.** `if( gamepad_button_a() > 0 ) fire();` tire à chaque trame où le bouton est enfoncé : soixante tirs par seconde, et un seul appui d'un dixième de seconde en tire six. Dans `edges.c`, le même appui de 7 trames a compté 7 avec `> 0` et 1 avec `== 1`. Utilisez `== 1` pour « une fois par appui », `> 0` pour « tant qu'il est enfoncé ».

**Tester `== 1` pour quelque chose qui doit être vu.** `== 1` est vrai pendant **une trame**, et il n'est vrai que si le programme lit pendant cette trame. Une trame en dépassement ([chapitre 6](06-game-loop-and-timing.fr.md#ce-qui-se-passe-en-cas-de-dépassement)) est une trame pendant laquelle le programme ne lit pas. [`slow.c`](examples/ch08-input/slow.c) fait trop de travail pour que chaque passage prenne deux trames, et compte six appuis de deux trames de deux façons :

![slow.c après six appuis : == 1 en a compté 3, le test de transition en a compté 6](images/ch08-slow.png)

`A == 1` en a attrapé trois. Les trois autres ont été lus à leur *deuxième* trame (compteur 2). Le test « enfoncé maintenant et pas enfoncé à la lecture précédente », qui garde le compteur précédent, les attrape tous les six :

```c
        if( a == 1 )
            by_count++;
        if( a > 0 && previous <= 0 )
            by_edge++;
        previous = a;
```

(Un appui plus court que le passage, une seule trame, peut encore échapper aux deux : il a commencé et fini pendant que le programme était occupé.) Le remède est de garder la trame dans son budget, [que mesure le chapitre 6](06-game-loop-and-timing.fr.md#le-budget-de-cycles) ; le test avec le compteur précédent est la deuxième ligne de défense pour les entrées qu'il ne faut pas perdre.

**Oublier `select_gamepad` en changeant de joueur.** Les registres montrent la manette sélectionnée, donc une lecture pour le joueur 2 sans `select_gamepad( 1 )` auparavant lit la manette sélectionnée en dernier, et les deux joueurs se déplacent alors avec la même manette. Lisez à travers une seule fonction qui sélectionne (`pad_read`), et faites-le pour chaque port à chaque trame.

**Lire la manette dans `draw`.** Le dessin n'est censé rien changer ([chapitre 6](06-game-loop-and-timing.fr.md#la-forme-dune-boucle-de-jeu)), et une lecture dans `draw` le fait discrètement dépendre du port sélectionné et du fait que le dessin s'exécute ou non à cette trame. Lisez dans `update`, dans une structure, et dessinez à partir de l'état du jeu.

**Traiter -3600 comme une erreur.** C'est ce que lit une commande jamais touchée, et ce que lit *chaque* commande d'une manette absente. Testez `gamepad_is_connected()` pour le second cas, et `> 0` pour le premier.

**Changer d'état sur un bouton maintenu.** Un START qui met en pause sur `> 0` met en pause et reprend une trame sur deux tant qu'il est enfoncé. Tout ce qui bascule est un `== 1` (ou un `== -1`, « au relâchement » : utile pour les boutons qui ne doivent pas se déclencher quand le joueur les maintient pour autre chose).

**Utiliser `gamepad_direction` pour les transitions.** Elle ne signale que l'état maintenu. Un menu qui bouge sur `gamepad_direction` parcourt toute la liste en quelques trames ; utilisez les compteurs, avec [`pad_repeat`](#répétition-automatique-et-menu).

## Résumé

- Quatre ports, onze commandes numériques chacun. `select_gamepad( n )` choisit le port ; chaque lecture qui suit le concerne. `gamepad_is_connected()` est un simple oui ou non.
- Une lecture est un compteur de trames signé : positif, la commande est maintenue depuis autant de trames (`1` est la trame où elle s'est enfoncée), négatif, elle est relâchée depuis autant de trames (`-1` est la trame où elle a été relâchée), `-3600` signifie jamais touchée ou absente. Enfoncé, c'est `> 0`, tout juste enfoncé `== 1`, tout juste relâché `== -1` ; le matériel tient la comptabilité.
- Les entrées sont verrouillées au début de chaque trame. Lisez chaque manette une fois, dans une structure, dans `update` ; `draw` ne touche jamais à la manette.
- `gamepad_direction` donne des entiers (-1, 0, 1), `gamepad_direction_normalized` des flottants qui gardent une diagonale aussi longue qu'une ligne droite.
- Les compteurs rendent simples la répétition automatique (`held == 1`, ou `held >= delay` et toutes les `interval`), les temps de charge et les appuis longs.
- Deux joueurs, ce sont deux ports, chacun lu à travers son propre `Pad` ; une manette déconnectée lit -3600 partout, et un jeu décide s'il l'ignore ou s'il l'attend.
- Testez les entrées scriptées avec `v32shot` (n'importe quel port, `connect`, `press`, `tap`, `release`) ou `v32orun -p` (port 0).

Le [chapitre 9](09-sound.fr.md) donne au jeu son son.

---

← [7. Le graphisme](07-graphics.fr.md) · [Index](README.fr.md) · [9. Le son](09-sound.fr.md) →
