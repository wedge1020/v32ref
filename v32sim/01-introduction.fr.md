[English](01-introduction.md) | [Español](01-introduction.es.md) | **Français**

# 1. Introduction

Ce chapitre explique ce qu'est v32sim, ce qu'il modélise de la console et ce qu'il laisse de côté, jusqu'où vous pouvez lui faire confiance, les trois façons dont vous l'utiliserez, et deux détails sur lesquels s'appuient tous les chapitres suivants : quel BIOS s'exécute avant votre cartouche, et les deux façons de compter les trames. Il n'y a qu'une commande à taper, à la fin ; c'est au chapitre [3](03-first-session.fr.md) que le vrai travail commence. Si vous savez déjà ce qu'est un simulateur et voulez vous lancer, passez directement à l'[Installation](02-installing.fr.md).

## Sommaire

- [Ce qu'est v32sim](#ce-quest-v32sim)
- [Un simulateur, pas un émulateur](#un-simulateur-pas-un-émulateur)
- [Ce qu'il modélise](#ce-quil-modélise)
- [Jusqu'où vous pouvez lui faire confiance](#jusquoù-vous-pouvez-lui-faire-confiance)
- [Trois façons de l'utiliser](#trois-façons-de-lutiliser)
- [Le BIOS et les deux comptes de trames](#le-bios-et-les-deux-comptes-de-trames)
- [La place de v32sim dans la chaîne d'outils](#la-place-de-v32sim-dans-la-chaîne-doutils)
- [Ce que v32sim ne fait pas](#ce-que-v32sim-ne-fait-pas)

## Ce qu'est v32sim

Vircon32 est une console imaginaire : une machine définie par une spécification, avec un processeur 32 bits, un GPU qui dessine des régions de textures, une puce sonore à 16 canaux, quatre manettes et une carte mémoire ([le système en chiffres](../asmref.fr.md#aide-mémoire-du-système)). Son émulateur officiel sert à jouer. Il vous montre l'écran et joue le son, et c'est tout ce qu'il vous montre : quand un jeu se comporte mal, l'émulateur ne peut pas vous dire *pourquoi*.

**v32sim** est l'autre moitié. Il exécute les mêmes cartouches sur un modèle de la même machine, mais au lieu d'une fenêtre, il vous donne l'intérieur de la machine :

- un **débogueur** : s'arrêter sur n'importe quelle instruction, étiquette ou ligne de source ; avancer d'une instruction ou d'une ligne de C ou de Lua à la fois ; lire et modifier chaque registre, mot de mémoire et port d'E/S ; s'arrêter quand une valeur change ;
- un **banc de test** : piloter la machine depuis un script, appuyer sur des boutons de manette à des trames choisies, vérifier des valeurs et l'écran, et terminer avec un code de sortie utilisable par un Makefile ou une tâche d'intégration continue ;
- un **instrument de mesure** : combien des 250 000 cycles d'une trame votre programme utilise, combien de pixels il demande au GPU de dessiner, quelle fonction est chaude, trame par trame.

Il fonctionne de la même façon pour tous les langages qui produisent une cartouche Vircon32, parce qu'ils aboutissent tous au même code machine. Ce qui change avec le langage, c'est ce que v32sim peut vous dire de *votre* source : avec la cartouche seule, il montre des instructions ; avec les fichiers de débogage qu'écrivent `v32as -g`, `v32cc -g`, `v32lua -g` ou `v32c++ -g`, il montre vos étiquettes, fonctions, lignes de source et variables locales.

## Un simulateur, pas un émulateur

On emploie souvent les deux mots pour la même chose. Dans cette série, ils désignent des choses différentes, et cette différence explique l'essentiel de ce que v32sim fait et ne fait pas.

Un **émulateur** sert à *jouer*. Il doit avoir la bonne image et le bon son et suivre le temps réel ; la manière dont il y parvient le regarde. L'émulateur officiel de Vircon32 dessine avec OpenGL, joue le son avec OpenAL et lit votre clavier et vos manettes.

Un **simulateur** sert à *étudier*. Il doit calculer la même chose que la machine, pas à pas, et vous laisser regarder chaque pas ; il n'a pas besoin d'être rapide ni joli. v32sim n'a ni fenêtre ni haut-parleur. Il calcule l'image en logiciel, pour qu'une capture d'écran montre ce que la console montrerait, et il fait avancer l'état de la puce sonore (quel son, quel canal, quelle position). Il mixe aussi le son, mais seulement vers un fichier : `--audio=FILE` écrit un WAV (nécessite v32sim 20261224-dev ou plus récent, chapitre [16](16-language-aids-and-traces.fr.md#le-son-dans-un-fichier-wav----audio)).

La conséquence pour vous : v32sim est l'endroit où vous *trouvez* un bogue, et l'émulateur celui où vous *profitez* du jeu. Une cartouche qui s'exécute correctement dans v32sim s'exécute correctement sur la console, en ce qui concerne le processeur, la mémoire et les ports ; vérifier qu'elle a la bonne *image* et le bon *son* dans l'émulateur reste utile.

## Ce qu'il modélise

| Partie de la console | Dans v32sim |
|---|---|
| **Processeur** | les 64 instructions, les 16 registres et les trois registres internes (`IP`, `IR`, `IV`), la pile, les erreurs matérielles et le saut vers le gestionnaire d'erreurs du BIOS, 15 millions de cycles par seconde, l'instruction `wait` |
| **Mémoire** | les quatre pages : RAM (4M mots), BIOS, cartouche, carte mémoire, avec leurs règles de lecture et d'écriture |
| **Minuterie et générateur aléatoire** | les compteurs de date, d'heure, de trames et de cycles, et le générateur de nombres aléatoires, tels que la console les calcule |
| **GPU** | un moteur de rendu logiciel de l'écran 640 x 360 : effacement, dessin de régions avec zoom, rotation et mélange, la couleur de multiplication, et le **budget de pixels** par trame |
| **SPU** | les 16 canaux et la table des sons : ce qui joue, où, à quel volume et à quelle vitesse ; **pas d'audio en direct**, un fichier WAV avec `--audio` |
| **Manettes** | quatre, pilotées par des commandes ou un script (pas par votre clavier) |
| **Cartouche** | le programme, les textures et les sons d'un fichier `.v32`, vérifiés comme la console les vérifie |
| **Carte mémoire** | un fichier de carte tenu à jour avec le programme, trame par trame, comme le fait l'émulateur |
| **Périphériques v32io** | le clavier et la souris communautaires qui se branchent sur un port de manette, et les périphériques hôtes v32dev qui communiquent par la carte mémoire |

Deux éléments d'une session de débogage ne font pas partie de la console : la **console texte**, qui lit les caractères de la police du BIOS qu'un programme dessine et les rend sous forme de texte (pour qu'un script puisse vérifier ce que dit l'écran), et les **sauvegardes d'état**, qui figent toute la machine dans un fichier.

## Jusqu'où vous pouvez lui faire confiance

Un débogueur qui se trompe sur la machine est pire que pas de débogueur du tout. v32sim est vérifié par rapport à la **logique de console d'origine** : le source `ConsoleLogic` de l'émulateur officiel, compilé sans modification dans un ensemble d'outils sans affichage que le projet v32sim appelle l'*oracle*. Les mêmes cartouches sont exécutées sur les deux et leurs résultats comparés, instruction par instruction et mot de RAM par mot de RAM : le processeur sur des flux d'instructions aléatoires (*fuzzing*), l'horloge, la chronologie des erreurs, la carte mémoire, la minuterie et le générateur aléatoire, la validation des cartouches. Le document [V32SIMGAPS](https://github.com/wedge1020/v32sim/blob/main/docs/V32SIMGAPS.md) du projet liste chaque cas.

Ce qui diffère, d'après ce relevé, est petit et connu :

- les comportements que la console laisse à l'ordinateur hôte : `INT_MIN / -1`, et les nombres de décalages de 32 ou plus sur des hôtes autres que x86-64 ;
- les pixels exacts de l'écran rendu (le moteur de rendu de v32sim est le sien ; le budget, le mélange et les positions correspondent, un pixel au bord d'un sprite tourné peut ne pas correspondre).

Les instructions flottantes et la rotation des régions dessinées donnent le même résultat sur tous les ordinateurs hôtes (nécessite v32sim 20261224-dev ou plus récent) ; `--host-math` les laisse à la bibliothèque C et au processeur de votre ordinateur, comme le ferait une compilation de la logique de la console sur celui-ci.

Le chapitre 17 montre comment exécuter vous-même une cartouche sur l'oracle, le jour où vous soupçonnez v32sim plutôt que votre programme.

> [!IMPORTANT]
> « Conforme à la console » ne veut pas dire « conforme à ce que vous vouliez ». La surprise la plus fréquente lors d'une première session, c'est v32sim faisant exactement ce que dit le programme : une manette non connectée ignore ses boutons, la RAM n'est pas ce que vous supposiez au démarrage (`--dirty-ram`, chapitre [9](09-scripts-and-batch-mode.fr.md#des-exécutions-qui-se-répètent), le met à l'épreuve), une instruction flottante additionne volontiers deux entiers. Le chapitre [4](04-looking-at-the-machine.fr.md) rencontre le premier de ces cas.

## Trois façons de l'utiliser

**1. Une session de débogage.** Lancez v32sim avec une cartouche et aucune autre option, et il s'arrête à la première instruction que la console exécuterait et affiche une invite `v32sim>`. À partir de là, vous posez des points d'arrêt, lancez, avancez pas à pas et regardez autour de vous. Ce sont les chapitres 3 à 8.

```sh
v32sim bin/tally.v32
```

**2. Un script.** Les mêmes commandes, une par ligne, dans un fichier ou sur l'entrée standard, exécutées sans vous. Avec `-q`, la sortie ne contient que ce que vous avez demandé d'afficher, et `expect` transforme un affichage en une vérification qui fixe le code de sortie. C'est le sujet du chapitre 9 et des suivants.

```sh
v32sim -q bin/tally.v32 < sessions/first.cmd
```

**3. Une exécution sans affichage.** Pas d'invite du tout : `-r` lance la cartouche, `--fast` l'exécute aussi vite que l'hôte le permet au lieu de 60 trames par seconde, `--max-frames` l'arrête, et des options disent quoi rapporter à la fin. Voici une exécution complète du programme des chapitres 3 et 4, avec le bouton A appuyé pendant deux séries de trames, qui affiche le texte qu'il a laissé à l'écran :

```sh
$ v32sim -q -r -x --fast --max-frames=200 --input='A@10-12,A@40-41' --console bin/tally.v32
  TIME    3

  PRESSES 2
$ echo $?
2
```

Deux cents trames, soit plus de trois secondes de temps console, ont pris une fraction de seconde ; le programme a compté deux appuis sur A et trois secondes ; le code de sortie 2 indique que l'exécution s'est terminée à la limite de trames, et non sur un `hlt` (0) ou une erreur du processeur (3). Chacune de ces options a son chapitre.

Les trois ne sont qu'un seul programme. Une session peut faire tout ce que fait un script, un script est une session tapée à l'avance, et une exécution sans affichage est un script sans rien à taper.

## Le BIOS et les deux comptes de trames

Quand on allume une console Vircon32, le processeur ne démarre pas dans votre cartouche. Il démarre dans le **BIOS**, un petit programme situé dans sa propre page mémoire à `0x10000000`, qui prépare la machine puis saute au premier mot de la cartouche, `0x20000000`. Le BIOS contient aussi la police et le gestionnaire d'erreurs sur lesquels comptent toutes les cartouches.

Vous rencontrerez deux programmes BIOS :

| BIOS | Provenance | Avant votre cartouche | Sur une erreur du processeur |
|---|---|---|---|
| **StandardBios** | le paquet de l'émulateur officiel | affiche le logo Vircon32 et joue un son pendant environ 250 trames (quatre secondes) | un message plein écran avec l'erreur et trois nombres |
| **StubBios** | fourni avec v32sim | rien : votre cartouche démarre à la trame 2 | le même message, disposé sur la grille de la police pour que la console texte de v32sim puisse le lire, plus une ligne `V32ERR` pour les scripts |

StubBios a été écrit pour v32sim : il laisse la machine exactement dans l'état où StandardBios la laisse quand il saute à la cartouche (registres, ports, régions du GPU, son, RAM ; les tests de v32sim comparent les deux mot pour mot), seulement plus tôt. Les minuteries sont la seule différence, donc un programme qui initialise ses nombres aléatoires à partir du compteur de trames ou de l'horloge obtient des nombres différents. Tout dans cette série tourne sur StubBios ; le chapitre [2](02-installing.fr.md#quel-bios) montre comment v32sim choisit.

Comme le BIOS s'exécute en premier, il y a **deux façons de compter les trames**, et v32sim utilise les deux :

- **Les trames console** se comptent depuis la mise sous tension, BIOS compris. Le port `TIM_FrameCounter` compte ainsi, de même que `--max-frames`, `run N` et les numéros de trame de `--frame-stats`.
- **Les trames cartouche** se comptent depuis la première trame exécutée par votre programme : la trame 0 est celle pendant laquelle le BIOS a passé la main. L'entrée scriptée (`--input`) et les captures d'écran à des trames choisies (`--screenshot-at`) comptent ainsi, pour qu'un script de test ne change pas quand le BIOS change.

Avec StubBios, les deux diffèrent de deux ; avec StandardBios, d'environ 250. Quand un numéro de trame dans cette série pourrait être l'un ou l'autre, le texte précise lequel.

## La place de v32sim dans la chaîne d'outils

Tous les outils de langage pour Vircon32 aboutissent au même endroit : une cartouche `.v32` et, si vous les avez demandés, les fichiers de débogage à côté.

```mermaid
flowchart LR
    lua[".lua"] -->|"v32lua -g"| asm[".asm"]
    c[".c"] -->|"v32cc -g"| asm
    cpp[".cpp"] -->|"v32c++ -g"| c
    asm -->|"v32opt (facultatif)"| asm
    asm -->|"v32as -g"| vbin[".vbin"]
    vbin --> packrom
    packrom --> v32["cartouche .v32"]
    asm -.->|"v32as -g"| dbg["fichiers de débogage<br/>.vbin.debug .vbin.sym .vbin.vars"]
    v32 --> emu["émulateur Vircon32<br/>(jouer)"]
    v32 --> sim["v32sim<br/>(déboguer, tester, mesurer)"]
    dbg -.-> sim
```

| Fichier de débogage | Écrit par | Apporte à v32sim |
|---|---|---|
| `NAME.vbin.debug` | `v32as -g` (et aussi l'`assemble -g` officiel) | une table des adresses vers les lignes de source, avec les étiquettes et les noms de fonctions : `break _main`, `break game.c:40`, les lignes de source à chaque arrêt, `bt` |
| `NAME.vbin.sym` | `v32as -g` | les symboles avec leurs adresses et leurs tailles |
| `NAME.vbin.vars` | `v32as -g`, à partir de ce que `v32cc -g` et `v32lua -g` placent dans l'assembleur | les variables locales, leurs types et l'endroit où elles vivent |
| `NAME.asm.sym` | `v32cc -g` | les variables globales C avec leurs tailles |

v32sim les trouve tout seul : à côté de la cartouche, dans un dossier `obj/` voisin ou au-dessus, ou dans le dossier courant. Une cartouche construite sans eux s'exécute quand même ; vous voyez simplement des adresses au lieu de noms. Le chapitre 7 passe en revue chaque langage.

La console contenue dans v32sim est aussi une bibliothèque (`libv32core`, où un mot de la console occupe quatre octets de la mémoire de votre ordinateur), et l'émulateur v32emu est construit dessus.

## Ce que v32sim ne fait pas

- **Ce n'est pas un lecteur de jeux.** Pas de fenêtre, pas de son en direct, ni votre clavier ni votre manette. Utilisez l'émulateur pour jouer.
- **Il ne construit pas de cartouches.** Il lit des fichiers `.v32` ; votre compilateur, votre assembleur et `packrom` les fabriquent.
- **Il ne remplace pas les vraies règles du matériel par des règles plus indulgentes.** Une cartouche qui écrit dans la ROM reçoit la même erreur que sur la console ; le travail de v32sim est de s'arrêter et de vous montrer où.
- **Il ne devine pas ce que votre programme voulait dire.** Sans fichiers de débogage, il connaît des adresses et des instructions, pas des variables. Un mot de RAM est un nombre tant qu'un fichier de débogage ou une commande `label` ne le nomme pas (chapitre [4](04-looking-at-the-machine.fr.md#étiquettes-et-symboles)).

Suivant : [installer v32sim](02-installing.fr.md).

---

[Index](README.fr.md) · [2. Installation](02-installing.fr.md) →
