[English](06-game-loop-and-timing.md) | [Español](06-game-loop-and-timing.es.md) | **Français**

# 6. Boucle de jeu et timing

Un jeu Vircon32 est une boucle qui s'exécute une fois par **trame**, soixante fois par seconde, et fait les quatre mêmes choses à chaque fois : lire la manette, changer l'état du jeu, le dessiner, et dire à la console qu'il a terminé. Ce chapitre porte sur cette boucle et sur le **temps** : ce que fait la console à la frontière d'une trame et ce que `end_frame()` lui demande, combien un programme peut faire en une trame et comment le mesurer, ce qui se passe quand il en fait trop, comment compter les trames et les convertir en secondes, comment obtenir des nombres aléatoires, et comment organiser tout un jeu (titre, partie, game over) en machine à états. Il se termine par un petit jeu complet qui utilise tout cela, et par une liste des erreurs que l'on commet.

Il vous faut le [chapitre 5](05-c-on-vircon32.fr.md) (la machine à mots, les en-têtes) et une compilation qui fonctionne ([chapitre 4](04-the-build-pipeline.fr.md)). Les programmes se trouvent dans [`examples/ch06-loop/`](examples/ch06-loop/README.fr.md). Le dessin y est volontairement minimal (du texte, un sprite, des rectangles) ; le [chapitre 7](07-graphics.fr.md) traite correctement du graphisme, et le [chapitre 8](08-input.fr.md) de la manette.

## Sommaire

- [Le modèle de la trame](#le-modèle-de-la-trame)
  - [Ce que fait end_frame](#ce-que-fait-end_frame)
  - [Ce qui se passe en cas de dépassement](#ce-qui-se-passe-en-cas-de-dépassement)
- [La forme d'une boucle de jeu](#la-forme-dune-boucle-de-jeu)
- [Le budget de cycles](#le-budget-de-cycles)
  - [Mesurer avec le compteur de cycles](#mesurer-avec-le-compteur-de-cycles)
  - [Mesurer de l'extérieur : v32orun -b](#mesurer-de-lextérieur--v32orun--b)
  - [À quoi ressemble un dépassement](#à-quoi-ressemble-un-dépassement)
- [Compteurs de trames et minuteurs](#compteurs-de-trames-et-minuteurs)
  - [Des trames, pas des secondes](#des-trames-pas-des-secondes)
  - [Un compte à rebours et du texte clignotant](#un-compte-à-rebours-et-du-texte-clignotant)
  - [La date et l'heure](#la-date-et-lheure)
- [Les nombres aléatoires](#les-nombres-aléatoires)
- [Une machine à états pour le titre, la partie et le game over](#une-machine-à-états-pour-le-titre-la-partie-et-le-game-over)
  - [Avec un enum et un switch](#avec-un-enum-et-un-switch)
  - [Avec une table de fonctions](#avec-une-table-de-fonctions)
  - [Laquelle choisir](#laquelle-choisir)
- [Une démo complète : bounce](#une-démo-complète--bounce)
- [Pièges courants](#pièges-courants)
- [Résumé](#résumé)

## Le modèle de la trame

La console fonctionne par **trames**, 60 par seconde ([aide-mémoire du système](../asmref.fr.md#aide-mémoire-du-système)). Le CPU tourne à 15 000 000 cycles par seconde, exécute une instruction par cycle, et dispose donc de **250 000 cycles par trame** pour travailler. Rien d'autre dans le système ne s'exécute « en arrière-plan » pour votre programme : quand la trame est finie, l'image que le GPU a construite est affichée, et la trame suivante commence.

Une trame comporte trois parties ([comment se déroule une trame](../asmref.fr.md#déroulement-dune-trame)) :

```mermaid
flowchart LR
    A["<b>1. Début de trame</b><br/>TIM_FrameCounter + 1<br/>TIM_CycleCounter = 0<br/>drapeau d'attente effacé<br/>budget de pixels du GPU rechargé<br/>le SPU produit l'audio de cette trame<br/>état des manettes verrouillé"] --> B["<b>2. Le CPU s'exécute</b><br/>une instruction par cycle,<br/>jusqu'à WAIT ou HLT,<br/>ou 250 000 cycles,<br/>ou une erreur du CPU"]
    B --> C["<b>3. Fin de trame</b><br/>l'image est affichée<br/>une carte mémoire modifiée<br/>est réécrite"]
    C --> A
```

Quatre conséquences façonnent chaque jeu :

- **La frontière de trame est le battement de cœur.** Le compteur de trames avance une fois par trame, rien d'autre ne donne l'heure au programme, et tout ce que fait votre programme pendant une trame (toutes ses commandes de dessin et de son) est vu comme un seul lot.
- **Les entrées sont verrouillées au début de la trame.** Lire la manette deux fois dans la même trame donne la même réponse ; ce que vous lisez ne peut pas changer pendant que vous travaillez.
- **Une trame a un budget fixe de cycles**, et **une trame qui finit tôt ne rallonge pas la suivante.** Si votre programme termine son travail en 20 000 cycles et attend, les 230 000 autres cycles de cette trame sont tout simplement inutilisés.
- **Le GPU a lui aussi un budget** : l'équivalent de neuf écrans de pixels par trame ([budget de pixels du GPU](../asmref.fr.md#budget-de-pixels-du-gpu)). Les dessins qui le dépassent sont abandonnés. Le [chapitre 7](07-graphics.fr.md) en traite ; ce chapitre ne le mentionne que là où une erreur dans la boucle l'épuise.

### Ce que fait end_frame

`end_frame()` se trouve dans `time.h`, et c'est une seule instruction :

```c
// attend la fin de la trame courante
// (le CPU se bloque jusqu'au début de la trame suivante)
void end_frame()
{
    asm{ "wait" }
}
```

`WAIT` lève le drapeau d'attente du CPU ; le CPU cesse d'exécuter et **reprend au début de la trame suivante**, à l'instruction qui suit `WAIT` ([`WAIT`](../asmref.fr.md#wait)). C'est tout le mécanisme de cadencement. Il n'y a pas de minuteur à programmer ni de pause à régler : appelez `end_frame()` une fois par passage dans la boucle et la boucle tourne à 60 passages par seconde, tant que le travail tient dans le budget. L'attente cède le reste des cycles de la trame.

Là où le BIOS et la cartouche se rejoignent : la console démarre avec le BIOS, qui affiche son logo pendant environ 250 trames puis lance la cartouche. Le compteur de trames ne repart pas de zéro, donc **dans un programme, le compteur ne commence pas à 0** ; il commence là où le BIOS l'a laissé. (Dans les exécutions de ce chapitre, la première trame de la cartouche est la trame 250.) Les minuteurs doivent être des différences ([voir plus bas](#des-trames-pas-des-secondes)).

### Ce qui se passe en cas de dépassement

Si le programme n'atteint pas `WAIT` en 250 000 cycles, la console **coupe la trame** : l'image est affichée, la trame suivante commence, le compteur de cycles revient à 0, et le programme **continue là où il en était**. Rien n'est perdu et rien n'est répété ; le travail prend simplement plus d'une trame pour se terminer. Une boucle de jeu dont les passages prennent 1,5 trame de travail tourne à 40 passages par seconde, ce qui ressemble à un ralenti. [Plus bas](#à-quoi-ressemble-un-dépassement), on le montre avec de vrais chiffres.

## La forme d'une boucle de jeu

La boucle a la même forme dans chaque jeu, et c'est cette forme qui la garde simple. [`loop.c`](examples/ch06-loop/loop.c) en est la totalité :

```c
// tout l'état du jeu : une position et un nombre de trames
int player_x = 316;
int player_y = 170;
int frames = 0;

// 1. lire la manette et changer l'état (pas de dessin ici)
void update( void )
{
    int dx, dy;

    select_gamepad( 0 );
    gamepad_direction( &dx, &dy );

    player_x += dx * 3;
    player_y += dy * 3;
    frames++;
}

// 2. montrer l'état (aucune modification ici)
void draw( void )
{
    clear_screen( make_color_rgb( 20, 24, 40 ) );
    print_at( 8, 8, "Move the @ with the D-pad" );
    draw_int( 8, 28, "frames run by this program: ", frames );
    draw_int( 8, 48, "get_frame_counter():        ", get_frame_counter() );
    print_at( player_x, player_y, "@" );
}

int main( void )
{
    while( 1 )
    {
        update();
        draw();
        end_frame();       // 3. attendre la trame suivante
    }
    return 0;
}
```

![L'écran de loop.c après avoir maintenu la croix directionnelle vers la droite puis vers le bas : un @ en dessous et à droite du milieu, et les deux compteurs](images/ch06-loop.png)

(`draw_int` est un utilitaire de deux lignes de `hud.h` ; il transforme une étiquette et un nombre en texte avec `itoa`, comme le faisait `show.h` au chapitre 5.)

```mermaid
flowchart LR
    S(["début"]) --> I["initialiser le jeu"]
    I --> U["update :<br/>lire les entrées,<br/>changer l'état"]
    U --> D["draw :<br/>effacer, dessiner chaque<br/>objet à partir de l'état"]
    D --> E["end_frame :<br/>attendre la trame suivante"]
    E --> U
```

La raison de garder **update** et **draw** en deux fonctions, même dans un programme minuscule, est qu'elles obéissent à des règles différentes :

- **Update change l'état et ne dessine rien.** On peut l'exécuter sans écran : pour un test, pour un replay, pour une avance rapide, ou deux fois dans une trame si vous avez un jour besoin de rattraper un retard. Elle lit la manette, déplace les objets, compte les minuteurs, décide de ce qui se passe.
- **Draw lit l'état et ne change rien.** On peut la sauter, ou l'exécuter dans n'importe quel ordre, sans modifier le jeu. Elle efface l'écran puis dessine chaque objet à partir de l'état, si bien qu'elle n'a jamais à se souvenir de ce qu'elle a dessiné à la trame précédente.
- **Effacer, puis dessiner, à chaque trame.** `clear_screen` d'abord : la console n'efface pas l'image précédente pour vous, et une trame qui ne dessine pas quelque chose ne le montre pas. Tout redessiner à chaque trame est le modèle ; il n'y a pas de mémoire de sprites qui garde un objet à l'écran.

Les jeux de cette série prennent aussi trois habitudes. L'état vit dans **de simples globales ou une structure**, pas éparpillé dans des locales, pour que `draw` puisse le voir. Le mouvement s'exprime en **unités par trame** (pixels par trame, trames d'un minuteur) : la trame est l'horloge, donc une vitesse de 3 signifie 3 pixels par trame, soit 180 pixels par seconde. Et `end_frame()` est **appelée exactement une fois** par passage, à la fin.

## Le budget de cycles

Le budget est de **250 000 cycles par trame**, et un cycle est une instruction. Cela paraît beaucoup, et pour la plupart des jeux ça l'est : une trame de [`loop.c`](examples/ch06-loop/loop.c) coûte environ 5 400 cycles, 2 % du budget, presque entièrement en dessin de texte. Les chiffres des sections suivantes concernent du code tel que l'écrit v32cc, qui ne fait **aucune optimisation** : chaque locale vit en mémoire, donc chaque instruction C charge et stocke ([chapitre 5](05-c-on-vircon32.fr.md#ce-que-fait-le-matériel-et-ce-que-cela-coûte), et le [chapitre 18](18-advanced-features.fr.md) pour ce que récupère `v32opt`).

### Mesurer avec le compteur de cycles

`get_cycle_counter()` renvoie les cycles écoulés **dans la trame courante** : il vaut 0 au début de la trame et augmente de un par instruction ([port du temps](../asmref.fr.md#time)). Lisez-le le plus tard possible dans la trame et vous saurez quelle part de la trame votre programme a utilisée. [`budget.c`](examples/ch06-loop/budget.c) fait cela, et vous laisse changer la quantité de travail avec la croix directionnelle (HAUT ajoute 1 000 unités de travail factice par trame, BAS en retire) :

```c
// du travail : environ 14 cycles par unité tel que v32cc le compile
void do_work( int count )
{
    for( int i = 0; i < count; i++ )
        sink += i * 3;
}

int main( void )
{
    while( 1 )
    {
        // mise à jour
        select_gamepad( 0 );
        if( gamepad_up() == 1 )   units += 1000;
        if( gamepad_down() == 1 ) units -= 1000;
        if( units < 0 ) units = 0;
        do_work( units );

        // dessin (le chiffre de la trame précédente : celui de cette trame n'est pas encore connu)
        clear_screen( make_color_rgb( 20, 24, 40 ) );
        draw_int( 8,  8, "units of work:    ", units );
        draw_int( 8, 28, "cycles used:      ", used );
        draw_int( 8, 48, "percent of frame: ", used * 100 / CYCLES_PER_FRAME );
        draw_int( 8, 68, "frame counter:    ", get_frame_counter() );

        // le coût de toute la trame jusqu'ici, lu le plus tard possible
        used = get_cycle_counter();
        end_frame();
    }
    return 0;
}
```

Avec 12 000 unités de travail (douze appuis sur HAUT) :

![L'écran de budget.c : 12000 unités de travail, 174517 cycles utilisés, 69 pour cent de la trame](images/ch06-budget.png)

Le chiffre affiché est celui de la trame **précédente** (un programme ne peut pas afficher un nombre qu'il n'a pas encore mesuré), et il comprend *tout* jusqu'à la dernière instruction avant `end_frame()`, y compris le dessin : 174 517 cycles, 69 % du budget. Environ 14 cycles par unité de travail, une base d'environ 6 000 cycles pour les quatre lignes de texte, et à partir de là vous pouvez dire où se trouve le plafond : (250 000 - 5 900) / 14 = environ 17 000 unités.

> [!TIP]
> Le texte est la partie coûteuse d'un écran simple : `print_at` dessine un glyphe par caractère avec ses propres commandes GPU, environ 60 cycles chacun. Cent caractères font 6 000 cycles. Un écran de jeu avec un score et quelques étiquettes paie peu ; un écran rempli de texte paie beaucoup. Le [chapitre 7](07-graphics.fr.md) donne les chiffres.

### Mesurer de l'extérieur : v32orun -b

Vous pouvez aussi mesurer **sans modifier le programme** : l'exécuteur sans interface de v32sim, `v32orun`, affiche les cycles de chaque trame avec `-b`, une ligne par trame :

```text
FC <frame> <cycles> <overrun 0 or 1>
```

Lancez `budget` avec trois appuis scriptés sur HAUT (`-p` scripte la manette 0 ; `Up=1` appuie et `Up=-1` relâche, un par trame) et regardez quatre trames :

```sh
$ v32orun --bios StandardBios.v32 --cart bin/budget.v32 -f 400 -b \
      -p "300:Up=1;301:Up=-1;330:Up=1;331:Up=-1;360:Up=1;361:Up=-1" \
      | awk '/^FC/ && ($2==296||$2==302||$2==332||$2==362)'
FC 296 5923 0
FC 302 20267 0
FC 332 34353 0
FC 362 48353 0
```

La première ligne est la trame qui précède tout appui (5 923 cycles : le texte), et chaque tranche de 1 000 unités ajoute environ 14 000 cycles, comme le dit la mesure du programme lui-même. `-q` masque les messages de dépassement par trame, `-f` est le nombre de trames à exécuter (le BIOS en prend 250), et la sortie se termine par une ligne `STATUS` avec le nombre de trames, le total des cycles et `overruns=`. Quelques chiffres réels des programmes de ce chapitre :

| Programme | Cycles par trame | Sur 250 000 |
|---|---|---|
| `loop.c` (environ 90 caractères de texte) | 5 443 | 2,2 % |
| `states.c`, écran titre | 1 256 | 0,5 % |
| `states.c`, en jeu | 1 452 | 0,6 % |
| `ball.c`, titre / en jeu | 579 / 1 640 | 0,2 % / 0,7 % |
| `budget.c` à 12 000 unités | environ 175 000 | 69 % |

Ce que montre le tableau, c'est la place disponible : un jeu comme `ball.c` utilise bien moins d'un pour cent. Le budget compte quand vous avez des centaines d'objets à déplacer ou à tester en collision à chaque trame, et c'est là qu'interviennent l'organisation des données du [chapitre 5](05-c-on-vircon32.fr.md#structures-et-tableaux) et l'optimiseur du [chapitre 18](18-advanced-features.fr.md).

### À quoi ressemble un dépassement

[`overrun.c`](examples/ch06-loop/overrun.c) fait environ 340 000 cycles de travail par passage dans sa boucle, et compte les passages et les trames :

```c
while( 1 )
{
    // environ 340 000 cycles : plus que les 250 000 d'une trame
    for( int i = 0; i < 28000; i++ )
        sink += i * 3;

    loops++;

    clear_screen( make_color_rgb( 60, 20, 20 ) );
    draw_int( 8,  8, "passes of the loop:   ", loops );
    draw_int( 8, 28, "frames that went by:  ", get_frame_counter() - first_frame );
    draw_int( 8, 48, "frames per pass x100: ", ( get_frame_counter() - first_frame ) * 100 / loops );
    end_frame();
}
```

![L'écran de overrun.c : 75 passages dans la boucle, 149 trames écoulées, 198 trames par passage fois 100](images/ch06-overrun.png)

75 passages ont pris 149 trames : **deux trames par passage**, donc la boucle tourne à 30 passages par seconde. La vue trame par trame montre pourquoi :

```sh
$ v32orun --bios StandardBios.v32 --cart bin/overrun.v32 -f 270 -b | awk '/^FC/ && $2>=249 && $2<=254'
FC 249 20 0
FC 250 250000 1
FC 251 119093 0
FC 252 250000 1
FC 253 119018 0
FC 254 250000 1
```

Une trame sur deux utilise les 250 000 cycles complets et est **coupée** (la dernière colonne, 1 = dépassement) ; la trame suivante termine le passage avec les 119 000 cycles restants, atteint `WAIT`, et rend le reste de cette trame. L'exécuteur le dit aussi dans sa sortie : `F250: frame budget exhausted without WAIT`, et `overruns=` dans la ligne `STATUS` finale les compte.

Un dépassement n'est pas un plantage, et rien ne le signale au programme. Un jeu qui en fait **tourne lentement, par à-coups** : chaque passage est un multiple d'une trame, donc les objets qui se déplacent « de 3 pixels par trame » se déplacent de 3 pixels par *passage*. Deux choses le masquent, et une le révèle :

- Sur un émulateur rapide, le dépassement paraît fluide, parce que l'hôte affiche les trames quoi qu'il arrive.
- Le compteur de trames le révèle, comme ci-dessus : si `get_frame_counter()` avance de 2 ou plus entre deux passages de votre boucle, vous avez manqué une trame. Affichez la différence pendant le développement.
- **Le compteur de cycles ment après un dépassement.** Il repart de 0 à chaque début de trame, donc un programme qui le lit à la fin d'un passage en dépassement ne voit que les cycles de la *fin* (la mesure du programme lui-même affiche alors un chiffre trop petit) :

![L'écran de budget.c avec 20000 unités de travail : 36431 cycles utilisés, 14 pour cent, alors que la trame a dépassé](images/ch06-budget-over.png)

C'est `budget.c` avec 20 000 unités : 14 % n'est pas le coût de la trame (environ 290 000 cycles, l'équivalent de deux trames), c'est la distance parcourue dans la *deuxième* trame au moment où le programme a lu le compteur. Mesurez avec `v32orun -b` quand vous soupçonnez un dépassement : il compte les cycles par trame de l'extérieur.

## Compteurs de trames et minuteurs

`time.h` vous fournit :

| Fonction ou macro | Renvoie |
|---|---|
| `get_frame_counter()` | les trames depuis la mise sous tension ou la réinitialisation ; vaut 1 pendant la première trame |
| `get_cycle_counter()` | les cycles écoulés dans la trame courante |
| `get_date()` | la date de la console : l'année dans les 16 bits de poids fort, les jours écoulés dans l'année dans les 16 de poids faible (0 est le 1er janvier) |
| `get_time()` | les secondes écoulées depuis 00:00 du jour courant (0 à 86399) |
| `translate_date( date, &d )` | remplit un `date_info` avec `year`, `month` (1 à 12) et `day` |
| `translate_time( time, &t )` | remplit un `time_info` avec `hours`, `minutes` et `seconds` |
| `end_frame()` | attend la trame suivante |
| `sleep( frames )` | `end_frame()` en boucle jusqu'à ce que ce nombre de trames soit passé (des **trames**, pas des secondes ; bloque le programme) |
| `frames_per_second` | la macro 60 |
| `frame_time` | la macro `( 1.0 / frames_per_second )`, une trame en secondes |

### Des trames, pas des secondes

**Comptez en trames.** Le temps dans un jeu est le nombre de trames écoulées : il est exact (une trame est une trame, que l'hôte soit rapide ou lent), il s'arrête quand vous cessez de compter, il se rejoue à l'identique à chaque fois, et il n'a besoin d'aucune conversion tant que vous ne l'affichez pas. Les secondes (`get_time()`) viennent de l'horloge de l'hôte, avancent une fois par seconde, et servent à afficher l'heure, pas au gameplay.

Il y a deux façons de chronométrer quelque chose en trames :

- **Comparer au compteur de trames.** Retenez `start = get_frame_counter()` et testez `get_frame_counter() - start`. Le minuteur continue de tourner quand le jeu est en pause, et c'est une *différence*, donc peu importe que le compteur n'ait pas commencé à 0.
- **Décompter (ou compter) une variable.** Chaque mise à jour fait `time_left--`. Celui-ci **s'arrête quand vous cessez de mettre à jour** (une pause, un menu), ce que veut généralement un jeu. `ball.c` ci-dessous l'utilise.

### Un compte à rebours et du texte clignotant

[`timers.c`](examples/ch06-loop/timers.c) montre la première sorte, avec toutes les conversions dont vous aurez besoin :

```c
#define COUNTDOWN_FRAMES ( 10 * frames_per_second )     // dix secondes

int start = get_frame_counter();

while( 1 )
{
    int elapsed   = get_frame_counter() - start;
    int remaining = COUNTDOWN_FRAMES - elapsed;
    if( remaining < 0 )
        remaining = 0;

    draw_int(   8,  28, "whole seconds:          ", elapsed / frames_per_second );
    draw_float( 8,  48, "seconds (float):        ", elapsed * frame_time );
    draw_int(   8,  88, "countdown, seconds left: ", ( remaining + frames_per_second - 1 ) / frames_per_second );

    // texte clignotant : visible 30 trames, caché 30 trames
    if( ( elapsed / 30 ) % 2 == 0 )
        print_at( 8, 118, "** BLINK **" );
    ...
```

![L'écran de timers.c, 230 trames après le début : 3 secondes entières, 3.83333 secondes, 370 trames de compte à rebours restantes, 7 secondes restantes, millisecondes 3000 contre 3833, et l'horloge](images/ch06-timers.png)

- **Des secondes à partir de trames**, c'est une division par `frames_per_second`. En entiers, elle tronque (230 trames font 3 secondes entières) ; en flottant, `elapsed * frame_time` donne 3.83333.
- **Un compte à rebours affiché en secondes arrondit vers le haut** : `( remaining + 59 ) / 60`. Avec un simple `/ 60`, l'affichage indique 0 pendant toute la dernière seconde, alors qu'un joueur s'attend à voir 1 jusqu'à ce que le temps soit écoulé.
- **Le clignotement**, c'est le nombre de trames divisé par la demi-période, modulo 2. `( elapsed / 30 ) % 2` est visible pendant 30 trames et caché pendant 30 : deux clignotements par seconde. Comptez `elapsed` à partir du début propre à l'état (l'écran titre le fait à partir de `title_frames` dans `ball.c`) pour que le clignotement commence toujours « visible ».
- **La division entière du temps**, l'erreur classique, correspond à l'avant-dernière paire de lignes de la capture. `elapsed / 60 * 1000` divise d'abord et avance par pas de 1000 (3000) ; `elapsed * 1000 / 60` multiplie d'abord et est exact (3833). Multipliez d'abord, divisez en dernier ; le produit ne déborde qu'après environ 2 millions de trames, neuf heures de jeu. Et `1 / 60` en entiers vaut 0, donc `elapsed * ( 1 / 60 )` vaut toujours 0 : écrivez `1.0 / 60`, ou utilisez `frame_time`.

### La date et l'heure

`get_date()` et `get_time()` sont l'horloge de la console, qui vient de la machine hôte. C'est ce qu'utilisent un écran d'horloge, un horodatage « dernière partie » ou un puzzle à graine quotidienne ; ce ne sont **pas** des minuteurs de jeu (résolution d'une seconde), et ils ne sont pas stables d'un hôte ou d'une exécution à l'autre. `translate_date` et `translate_time` remplissent les structures de `time.h` ; la moitié inférieure de la capture ci-dessus montre le résultat :

```c
date_info date;
time_info time;
translate_date( get_date(), &date );
translate_time( get_time(), &time );
// date.year, date.month, date.day ; time.hours, time.minutes, time.seconds
```

(La capture montre l'horloge de la machine qui l'a prise. `v32orun --fixed-time` fixe une date et une heure pour les exécutions qui doivent se répéter, comme les tests.) Les structures `date_info` et `time_info` sont celles des en-têtes d'origine et s'utilisent par leur nom d'étiquette, comme l'a noté le chapitre 5.

> [!NOTE]
> `translate_date` dans l'en-tête d'origine considère une année comme bissextile quand elle est divisible par 4 et pas par 100, elle se trompe donc pour des années comme 2000 qui sont divisibles par 400. Cela ne compte que si vous affichez des dates de ces années.

## Les nombres aléatoires

`misc.h` contient le générateur de nombres aléatoires de la console, deux fonctions qui lisent et écrivent un port d'E/S ([RNG](../asmref.fr.md#rng)) :

```c
int rand()                  // la valeur courante du générateur, puis il avance
void srand( int seed )      // fixe la valeur courante (une graine de 0 est ignorée)
```

Le générateur est un générateur congruentiel linéaire, `next = ( current * 48271 ) mod 2147483647`, donc `rand()` renvoie un nombre de **1 à 2 147 483 646** : jamais négatif et jamais 0. Trois règles en découlent :

- **Sans graine, la séquence est la même à chaque mise sous tension.** Après une réinitialisation, les premières valeurs sont 1, 48271, 182605794 et ainsi de suite. C'est parfois ce que vous voulez (un test, un replay, un puzzle fixe). Pour un jeu qui doit être différent à chaque fois, donnez-lui une graine.
- **La même graine donne la même séquence.** `srand( 12345 )` fait que les valeurs suivantes sont 12345, 595905495, ... à chaque fois.
- **Réduisez la plage avec `%`, pas avec `&`.** Les bits de poids faible de ce genre de générateur sont faibles, et `rand() % n` pour un petit `n` convient.

[`random.c`](examples/ch06-loop/random.c) fait tout cela :

```c
// un entier aléatoire de low à high, tous deux inclus
int random_range( int low, int high )
{
    return low + rand() % ( high - low + 1 );
}

// un flottant aléatoire de 0 jusqu'à 1 (non compris)
float random_unit( void )
{
    return ( rand() % 10000 ) / 10000.0;
}
```

![L'écran de random.c : le premier rand() vaut 1 et le deuxième 48271 ; srand(12345) donne 12345 puis 595905495 et de nouveau 12345 ; 6000 lancers de dé donnent environ 1000 de chaque face ; un flottant aléatoire et un entier aléatoire de -5 à 5](images/ch06-random.png)

Les deux premières lignes sont le début sans graine (1 et 48271) ; puis `srand( 12345 )` relance la séquence et la même graine la répète. Les six faces de 6 000 lancers tombent près de 1 000 chacune, dans les limites du hasard normal.

**Initialiser la graine à partir de l'horloge** est la façon habituelle d'obtenir une partie différente à chaque fois. Deux sources sont disponibles, et aucune n'est bonne seule : `get_time()` ne change qu'une fois par seconde, et `get_frame_counter()` est le même au même point de chaque mise sous tension. Combinez-les, comme le fait `random.c` (`srand( get_time() * 60 + get_frame_counter() )`), ou mieux, **initialisez la graine au moment où le joueur appuie sur START sur l'écran titre** : le timing humain est la partie imprévisible, et le compteur de trames y est différent à chaque fois. `ball.c` fait cela :

```c
srand( get_frame_counter() + 1 );     // une partie différente à chaque appui sur START
```

(Le `+ 1` empêche la graine de valoir 0, ce que `srand` ignore.)

## Une machine à états pour le titre, la partie et le game over

Un jeu est rarement un seul corps de boucle. Il a un écran titre, la partie, une pause, un écran de game over, et chacun lit les entrées et dessine différemment. L'outil pour cela est une **machine à états** : le jeu est toujours dans exactement un *état*, `update` et `draw` font ce que dit cet état, et l'état change à des moments définis.

```mermaid
stateDiagram-v2
    [*] --> TITLE
    TITLE --> PLAY: START
    PLAY --> PAUSED: START
    PAUSED --> PLAY: START
    PLAY --> GAME_OVER: temps écoulé
    GAME_OVER --> TITLE: START
```

### Avec un enum et un switch

L'état est un `enum`, une globale contient la valeur courante, et `update` et `draw` font chacune un switch dessus. [`states.c`](examples/ch06-loop/states.c) est un petit jeu à trois états : START commence, A marque un point, au bout de cinq secondes la partie est finie, et START revient au titre :

```c
enum State { STATE_TITLE, STATE_PLAY, STATE_GAME_OVER };

enum State state = STATE_TITLE;
int score     = 0;
int time_left = 0;            // trames

// chaque changement d'état passe par ici, donc entrer dans un état a un seul endroit pour préparer les choses
void change_state( enum State next )
{
    if( next == STATE_PLAY )
    {
        score = 0;
        time_left = 5 * frames_per_second;
    }
    state = next;
}

void update( void )
{
    select_gamepad( 0 );

    switch( state )
    {
        case STATE_TITLE:
            if( gamepad_button_start() == 1 )
                change_state( STATE_PLAY );
            break;

        case STATE_PLAY:
            if( gamepad_button_a() == 1 )
                score++;
            time_left--;
            if( time_left <= 0 )
                change_state( STATE_GAME_OVER );
            break;

        case STATE_GAME_OVER:
            if( gamepad_button_start() == 1 )
                change_state( STATE_TITLE );
            break;
    }
}
```

`draw` est un second `switch` sur le même enum. La boucle de `main` est celle de [`loop.c`](#la-forme-dune-boucle-de-jeu) et n'a aucune idée qu'il existe des états.

![Quatre écrans de states.c : le titre, la partie avec le score et les secondes restantes, le game over avec le score, et de nouveau le titre](images/ch06-states.png)

Deux détails valent d'en prendre l'habitude. **Chaque changement d'état passe par une seule fonction**, `change_state`, où va le code « d'entrée dans l'état » (remettre le score à zéro, lancer le minuteur, jouer un son) : écrit dans `update` à la place, il serait répété à chaque endroit qui change d'état. Et **`gamepad_button_start() == 1` est un appui, pas un maintien** : un bouton indique depuis combien de trames il est enfoncé, 1 à la première, donc `== 1` ne se déclenche qu'une fois. Maintenu sur le titre et testé avec `> 0`, START lancerait la partie et, toujours enfoncé, la mettrait en pause à la trame suivante. (Le [chapitre 8](08-input.fr.md) en traite.)

Comme un `switch` sur un enum avec cinq cas proches ou plus est une [table de sauts](05-c-on-vircon32.fr.md#énumérations-switch--static-et-inline), l'aiguillage coûte une poignée d'instructions quel que soit le nombre d'états.

### Avec une table de fonctions

Le même jeu, avec l'aiguillage retourné comme un gant : [`states_table.c`](examples/ch06-loop/states_table.c) donne à chaque état trois fonctions propres, **enter**, **update** et **draw**, et une **table** de ces fonctions indexée par l'enum :

```c
enum State { STATE_TITLE, STATE_PLAY, STATE_GAME_OVER, STATE_COUNT };

// ce que peut faire un état : se préparer, se mettre à jour, se dessiner (les types de pointeurs sont vérifiés)
typedef struct
{
    void ( *enter )( void );
    void ( *update )( void );
    void ( *draw )( void );
} StateFunctions;

// la table : une ligne par état, dans l'ordre de l'enum (données constantes, donc en ROM)
const StateFunctions states[ STATE_COUNT ] =
{
    [ STATE_TITLE ]     = { title_enter, title_update, title_draw },
    [ STATE_PLAY ]      = { play_enter,  play_update,  play_draw  },
    [ STATE_GAME_OVER ] = { over_enter,  over_update,  over_draw  },
};

void change_state( enum State next )
{
    state = next;
    states[ state ].enter();
}

int main( void )
{
    while( 1 )
    {
        select_gamepad( 0 );
        states[ state ].update();

        clear_screen( make_color_rgb( 20, 24, 40 ) );
        states[ state ].draw();

        end_frame();
    }
    return 0;
}
```

Les fonctions sont ordinaires (`play_update` est le cas `STATE_PLAY` de la première version, mot pour mot). La boucle principale appelle **à travers un pointeur**, `states[ state ].update()`, et `change_state` appelle le `enter` du nouvel état. Un pointeur de fonction, `void ( *update )( void )`, fait un mot, une adresse dans la cartouche, et l'appeler est un `call` indirect. C'est une autre construction **au-delà du dialecte d'origine**, qui n'a pas de déclarateurs de pointeurs de fonction (le compilateur d'origine répond `expected a type`) ; c'est du C ordinaire avec v32cc, et la table est un tableau `const` de structures, elle se trouve donc en ROM comme n'importe quel autre ([chapitre 5](05-c-on-vircon32.fr.md#const-la-rom-et-lemplacement-des-données)). Les initialiseurs désignés `[ STATE_PLAY ] = ...` gardent chaque ligne liée à sa valeur d'enum quel que soit l'ordre dans lequel elles sont écrites.

Les deux versions se comportent de la même façon, et coûtent presque autant : **1 452 cycles par trame en jeu avec le switch, 1 446 avec la table**, mesurés avec `v32orun -b`. Les captures sont identiques, voici donc les quatre moments de la version avec table :

![Quatre écrans de states_table.c : le titre, la partie, le game over, de nouveau le titre : identiques à states.c](images/ch06-states_table.png)

### Laquelle choisir

| | enum et `switch` | table de fonctions |
|---|---|---|
| le code d'un état | réparti entre `update`, `draw` et `change_state` | regroupé, dans ses propres fonctions |
| ajouter un état | un cas dans chaque switch, plus l'enum | l'enum, une ligne, trois fonctions |
| code partagé entre états | facile : il se place au-dessus du switch | nécessite une fonction que plusieurs états appellent |
| la boucle | ne sait rien des états | ne sait rien des états non plus |
| un cas oublié | le compilateur n'avertit pas ; le switch ne fait rien | une **ligne manquante est un zéro** : `states[ n ].update()` appelle l'adresse 0, ce qui plante ; gardez `STATE_COUNT` et la table ensemble |
| coût | quelques instructions d'aiguillage | un chargement et un appel indirect ; la même chose, en pratique |

Utilisez le **switch** pour une poignée de petits états : c'est le moins de code, et vous voyez tout le jeu à un seul endroit. Passez à la **table** quand chaque état a du vrai code à lui (un menu avec un curseur, la partie, un écran de meilleurs scores, une page de réglages), parce qu'alors le fichier cesse d'être trois longs switches qui ne partagent que l'enum. Cela suffit aussi pour ce que font les trois tutoriels : Pong, Snake et le scroller ont chacun un titre, la partie et un game over, et la machine à états est ce qui garde `main` à trois lignes.

## Une démo complète : bounce

[`ball.c`](examples/ch06-loop/ball.c) assemble le tout : un jeu avec un écran titre, une balle qui rebondit sur les murs, une pause sur START, un compte à rebours de 15 secondes affiché sous forme de barre, et un écran de game over avec le nombre de rebonds. Il utilise tout ce qui précède : la boucle update/draw, les trames comme horloge, les nombres aléatoires et une machine à états à quatre états (de la sorte enum et switch, puisque chaque état est court).

```mermaid
stateDiagram-v2
    [*] --> TITLE
    TITLE --> PLAY: START (graine des nombres aléatoires)
    PLAY --> PAUSED: START
    PAUSED --> PLAY: START
    PLAY --> GAME_OVER: 900 trames de jeu
    GAME_OVER --> TITLE: START
```

Le programme commence par les indications de cartouche (une texture, `sprites.png`, produite par [`make_assets.py`](examples/ch06-loop/make_assets.py) : une balle blanche ombrée dans les premiers 32 x 32 et un bloc plein à côté), et son **état** est une structure et quelques globales :

```c
#title "bounce"
#texture TEX_SPRITES "assets/sprites.png"

enum State { STATE_TITLE, STATE_PLAY, STATE_PAUSED, STATE_GAME_OVER };

// la balle : centre, vitesse en pixels par trame, teinte
typedef struct
{
    int x, y;
    int vx, vy;
    int color;
} Ball;

enum State state = STATE_TITLE;
Ball ball;
int bounces   = 0;
int time_left = 0;               // trames de jeu restantes
int title_frames = 0;            // trames passées sur le titre (pour le clignotement)
```

**Commencer une partie** initialise le générateur et choisit une direction et une vitesse aléatoires. `change_state` est le seul endroit qui sait ce que signifie entrer dans un état :

```c
// une vitesse aléatoire : 2 à 5 pixels par trame, dans une direction aléatoire
int random_speed( void )
{
    int speed = 2 + rand() % 4;
    return ( rand() % 2 ) ? speed : -speed;
}

void start_game( void )
{
    srand( get_frame_counter() + 1 );     // une partie différente à chaque appui sur START

    ball.x = ( FIELD_LEFT + FIELD_RIGHT ) / 2;
    ball.y = ( FIELD_TOP + FIELD_BOTTOM ) / 2;
    ball.vx = random_speed();
    ball.vy = random_speed();
    ball.color = color_white;

    bounces = 0;
    time_left = PLAY_FRAMES;
}

void change_state( enum State next )
{
    if( state == STATE_TITLE && next == STATE_PLAY )
        start_game();

    if( next == STATE_TITLE )
        title_frames = 0;

    state = next;
}
```

Passer de la pause à la partie n'appelle *pas* `start_game`, parce que `change_state` vérifie que l'ancien état était le titre : reprendre garde la balle et le temps. **Update** est la partie à lire attentivement, parce que la pause n'est rien de plus que *ne pas appeler `update_play`* :

```c
case STATE_PLAY:
    if( gamepad_button_start() == 1 )
        change_state( STATE_PAUSED );
    else
        update_play();
    break;

case STATE_PAUSED:
    if( gamepad_button_start() == 1 )
        change_state( STATE_PLAY );
    break;
```

`update_play` déplace la balle selon sa vitesse, la fait rebondir en inversant la vitesse et en bornant la position quand elle franchit un mur, compte un rebond, et fait `time_left--`, ce qui explique pourquoi le compte à rebours reste immobile pendant une pause (c'est le minuteur de la sorte variable). **Draw** a un seul cas pour PLAY et PAUSED (la pause dessine la même scène, et ajoute un mot), un écran différent pour le titre et pour le game over, et le clignotement du titre :

```c
case STATE_TITLE:
    print_at( 270, 140, "B O U N C E" );

    // clignotement : visible une demi-seconde, caché une demi-seconde
    if( ( title_frames / 30 ) % 2 == 0 )
        print_at( 250, 200, "press START" );
    break;

case STATE_PLAY:
case STATE_PAUSED:
    draw_field();
    draw_ball();
    print_at( 16, 14, "TIME" );
    draw_int( 540, 14, "bounces ", bounces );

    if( state == STATE_PAUSED )
        print_at( 275, 170, "PAUSED" );
    break;
```

Les murs et la barre de temps sont une seule région, le bloc plein, **étirée** à n'importe quelle taille avec l'échelle de dessin (`fill_rect` fixe l'échelle, dessine, et remet la couleur), et la largeur de la barre est la fraction du temps restant, **en multipliant d'abord** (`time_left * 400 / PLAY_FRAMES`) pour que la division entière n'arrondisse pas à zéro. La balle est teintée avec `set_multiply_color`, et A lui donne une couleur aléatoire. Le [chapitre 7](07-graphics.fr.md) explique les régions, les points d'ancrage, l'échelle et la teinte ; le programme ne fait que les utiliser.

Les captures viennent d'une exécution scriptée : START à la trame 300 commence la partie, A à 380 recolore la balle, START à 450 met en pause et à 520 reprend, et le compte à rebours se termine vers la trame 1270 :

```text
1 connect 0 1
300 tap 0 start
380 tap 0 a
450 tap 0 start
520 tap 0 start
```

| Titre (trame 275) | En jeu (trame 420) |
|---|---|
| ![L'écran titre : B O U N C E et les mots press START](images/ch06-ball-title.png) | ![La partie : les murs, une balle verte, la barre de temps presque pleine et le nombre de rebonds](images/ch06-ball-play.png) |
| **En pause (trame 480)** | **Game over (trame 1330)** |
| ![La même scène avec le mot PAUSED au milieu ; la barre de temps est plus courte qu'avant](images/ch06-ball-paused.png) | ![L'écran de game over : GAME OVER, bounces 16, press START](images/ch06-ball-gameover.png) |

```sh
$ v32shot StandardBios.v32 bin/ball.v32 ball.script obj/shot 275 420 480 1330
```

(`v32shot` écrit `obj/shot275.ppm` et ainsi de suite ; n'importe quel outil d'image les convertit en PNG.) Le jeu coûte environ 1 640 cycles par trame en jeu, 0,7 % du budget.

## Pièges courants

**Oublier `end_frame()`.** Le programme ne cesse pas de fonctionner, et c'est bien le problème : la console coupe chaque trame au bout de 250 000 cycles et la boucle enchaîne les passages entre deux. [`noendframe.c`](examples/ch06-loop/noendframe.c) est une boucle qui dessine un nombre et oublie d'attendre. En 150 trames, elle a fait 11 004 passages, environ 73 par trame, chacun avec un `clear_screen` et deux lignes de texte envoyés au GPU :

![L'écran de noendframe.c : passages dans la boucle 11004, compteur de trames 401](images/ch06-noendframe.png)

```text
F299: frame budget exhausted without WAIT
STATUS FRAMES_EXHAUSTED frames=300 cycles=12536059 ip=20000038 overruns=50 gpu_dropped=136410 (in 50 frames, first F250: over the GPU's 9-screen pixel budget)
```

Chaque trame est un dépassement, et le GPU a abandonné 136 410 dessins en 50 trames : c'est le budget de pixels, et non le CPU, qui lâche en premier. Un jeu écrit ainsi exécuterait sa logique des dizaines de fois par trame (si bien que tout se déplace à la mauvaise vitesse), consommerait le CPU de l'hôte, et dessinerait de façon peu fiable. Si quelque chose va beaucoup trop vite, vérifiez que `end_frame()` est dans la boucle et qu'il est atteint à chaque passage (un `continue` qui le saute est une façon courante de le perdre).

**Les boucles d'attente active.** Attendre quelque chose en tournant à vide, `while( get_frame_counter() < until ) { }`, n'utilise pas `end_frame()`, donc le programme ne fait rien de visible et ne lit aucune entrée tant qu'elle n'est pas finie. [`busywait.c`](examples/ch06-loop/busywait.c) attend deux secondes quand vous appuyez sur B ; le compteur continue d'avancer, et le rapport de l'exécuteur aussi :

```text
FC 300 2420 0
FC 301 250000 1
FC 302 250000 1
...
FC 420 250000 1
FC 421 11 0
```

Chaque trame de l'attente représente 250 000 cycles pleins à ne rien faire (et l'écran garde la dernière image : pas de mise à jour, pas de dessin, pas de lecture des entrées). Attendez **en trames dans la boucle principale** : un compteur que vous décrémentez à chaque mise à jour, comme dans `states.c`. `sleep( frames )` de `time.h` est correct (il appelle `end_frame()` à l'intérieur), mais il bloque lui aussi : rien d'autre ne se passe tant qu'il ne rend pas la main. Utilisez-le pour un écran de démarrage, jamais dans un jeu qui doit rester réactif.

**Travailler après `end_frame()`.** Le code qui suit `end_frame()` s'exécute au *début de la trame suivante*, et ce qu'il dessine est effacé par le `clear_screen` suivant, qui est la première chose que fait la boucle. [`afterframe.c`](examples/ch06-loop/afterframe.c) :

```c
clear_screen( make_color_rgb( 20, 24, 40 ) );
print_at( 8, 8, "drawn before end_frame: visible" );
end_frame();
print_at( 8, 28, "drawn after end_frame: never seen" );
```

![L'écran de afterframe.c : seule la première ligne de texte est visible](images/ch06-afterframe.png)

Seule la première ligne est jamais affichée. La règle : **tout ce qui doit être vu est dessiné avant `end_frame()`, et `end_frame()` est la dernière instruction de la boucle.** Il en va de même pour les commandes de son et tout ce qui est envoyé à un périphérique : cela prend effet dans la trame où c'est émis. (Les mises à jour de l'état après `end_frame()` sont sans conséquence ; il s'agit uniquement de l'ordre du dessin, de l'effacement et de l'attente.)

**La division entière du temps.** `elapsed / 60 * 1000` avance par pas d'une seconde, `1 / 60` vaut 0, un compte à rebours qui arrondit vers le bas affiche 0 pendant toute sa dernière seconde ; voir [des trames, pas des secondes](#un-compte-à-rebours-et-du-texte-clignotant) plus haut.

**Lire le compteur de cycles après un dépassement**, ce qui ne mesure que la fin de la deuxième trame ([voir plus haut](#à-quoi-ressemble-un-dépassement)).

**Utiliser des secondes pour le gameplay.** `get_time()` a une résolution d'une seconde et vient de l'horloge de l'hôte ; un minuteur de jeu bâti dessus avance par saccades, ne peut pas être mis en pause, et diffère d'une exécution à l'autre. Utilisez des trames.

**Un mouvement qui dépend de la fréquence de trames, sans s'en rendre compte.** Une vitesse écrite en « pixels par trame » est juste tant que la boucle tient sa trame. Si un niveau a tant de choses à l'écran que le budget est dépassé, tout le jeu ralentit, par paliers, et pas qu'un peu. Mesurez l'écran le plus chargé avec `v32orun -b` avant de décider qu'il est assez rapide.

**Une graine constante.** `srand( 1234 )` dans le code rend chaque partie identique, ce qui est un bogue dans un jeu et une fonctionnalité dans un test. Et `srand( 0 )` ne fait rien.

## Résumé

- La console tourne à **60 trames par seconde**, de 250 000 cycles chacune, une instruction par cycle. `end_frame()` est l'instruction `WAIT` : elle cède le reste de la trame et reprend au début de la trame suivante. C'est tout le cadencement.
- Une boucle de jeu, c'est **lire les entrées, mettre à jour, dessiner, `end_frame()`**. **Update** change l'état et ne dessine rien ; **draw** lit l'état, efface et dessine tout ; `end_frame()` vient en dernier, une fois par passage.
- Plus de 250 000 cycles entre deux `WAIT`, c'est un **dépassement** : la trame est coupée et le travail se termine dans la suivante, si bien que le jeu ralentit, par trames entières. Mesurez avec `get_cycle_counter()` lu tard dans la trame, ou de l'extérieur avec `v32orun -b`, qui affiche les cycles par trame et signale les dépassements.
- **Le temps, ce sont des trames.** `get_frame_counter()` compte depuis la mise sous tension (pas depuis votre programme), donc un minuteur est une différence ou une variable décomptée. Les secondes valent `frames / 60` ; multipliez avant de diviser. `get_date()` et `get_time()` sont l'horloge de l'hôte, pour l'affichage uniquement.
- **`rand()`** renvoie de 1 à 2 147 483 646 à partir d'un générateur qui se répète à chaque mise sous tension tant que vous ne l'initialisez pas avec **`srand`** ; initialisez la graine quand le joueur appuie sur START ; réduisez les plages avec `%`.
- Une **machine à états** est un enum et un switch, ou une table const de fonctions enter/update/draw (des pointeurs de fonction, au-delà du dialecte d'origine) ; tous les changements passent par un seul `change_state`.
- Les erreurs classiques sont un `end_frame()` manquant, une boucle d'attente active, dessiner après `end_frame()`, la division entière du temps, et se fier au compteur de cycles après un dépassement.

Ensuite : le graphisme, resté minimal ici. Le [chapitre 7](07-graphics.fr.md) porte sur les textures, les régions et les points d'ancrage, le dessin avec zoom, rotation, teinte et mélange, et le budget de pixels auquel se sont heurtés les pièges ci-dessus.

---

← [5. Le C sur Vircon32](05-c-on-vircon32.fr.md) · [Index](README.fr.md) · [7. Le graphisme](07-graphics.fr.md) →
