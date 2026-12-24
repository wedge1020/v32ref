[English](14-speed.md) | [Español](14-speed.es.md) | **Français**

# 14. Vitesse

Le chapitre 13 a mesuré le *jeu* : quelle part de la trame de la console il utilise. Ce chapitre mesure *v32sim* : combien de temps il lui faut, dans votre temps à vous, pour exécuter cette trame. Les deux n'ont rien à voir. Un jeu qui utilise 3 % du CPU de la console peut tout de même coûter à v32sim des secondes par minute de jeu, et le nombre de secondes dépend d'options qui ne changent rien de ce que le jeu peut voir.

Cela compte dès que les exécutions sont longues ou nombreuses : une suite de cent scripts de test (chapitre 12), un profil sur dix minutes de jeu, un test de fumée de chaque cartouche. Le programme est encore Starfall, depuis `v32as/examples/scroller`, avec START à la trame 30 et le canon maintenu de la trame 60 à la trame 2990. Tous les temps viennent d'une machine Linux ordinaire ; les vôtres seront différents, mais les rapports entre eux ne le seront pas beaucoup.

## Sommaire

- [Le temps réel, par défaut](#le-temps-réel-par-défaut)
- [Une autre vitesse : --frame-us](#une-autre-vitesse----frame-us)
- [Aussi vite que possible : --fast](#aussi-vite-que-possible----fast)
- [Où passe le temps de v32sim : --time-breakdown](#où-passe-le-temps-de-v32sim----time-breakdown)
- [La peinture, différée](#la-peinture-différée)
- [Turbo](#turbo)
- [Les mêmes résultats, quel que soit le mode](#les-mêmes-résultats-quel-que-soit-le-mode)
- [Choisir un mode](#choisir-un-mode)
- [Résumé](#résumé)

## Le temps réel, par défaut

Sauf indication contraire, v32sim tourne à la vitesse de la console, 60 trames par seconde, comme l'émulateur. Il exécute chaque trame aussi vite qu'il le peut, puis dort jusqu'à ce que les 16 666 microsecondes de la trame soient écoulées :

```sh
$ time v32sim -r -q --max-frames=300 --input='START@30,A@60-2990' bin/scroller.v32 </dev/null
real    0m5.61s
```

300 trames, cinq secondes, comme sur la console. C'est vrai aussi dans une session : `run 120` dans un fichier de commandes prend deux secondes, sauf si `--fast` est sur la ligne de commande ; c'est pourquoi le chapitre 9 vous a dit d'ajouter `--fast` à chaque script.

Le temps réel est le bon choix quand quelque chose *hors* du simulateur vit au rythme de l'horloge : vous, qui tapez sur un clavier v32io avec `--tty` (chapitre 10, où Ctrl-\ lève et rétablit la limite pendant que le programme tourne) ; un hôte v32dev dans un autre processus, ou un programme à l'autre bout d'une connexion `serial:tcp` (chapitre 15). Pour tout le reste, c'est attendre pour rien.

## Une autre vitesse : --frame-us

`--frame-us=N` fixe la durée d'une trame en microsecondes. Le double de la valeur par défaut fait jouer à mi-vitesse, ce qui est plus facile à suivre quand on regarde la console ou un terminal série :

```sh
$ time v32sim -r -q --max-frames=150 --frame-us=33333 --input='START@30,A@60-2990' bin/scroller.v32 </dev/null
real    0m5.02s
```

150 trames en cinq secondes : 30 trames par seconde. Un nombre plus petit va plus vite que le temps réel, et `--frame-us=0` équivaut à `--fast`.

## Aussi vite que possible : --fast

`--fast` ne dort jamais. Dix fois plus de trames :

```sh
$ time v32sim -r -q --fast --max-frames=3000 --input='START@30,A@60-2990' bin/scroller.v32 </dev/null
real    0m7.00s
```

3000 trames, ce sont 50 secondes de jeu sur la console, faites en 7 secondes, environ sept fois le temps réel. C'est une accélération décevante pour un jeu qui utilise 3 % du CPU de la console : le CPU de 3000 trames ne représente que 24 millions d'instructions. Quelque chose d'autre que le CPU doit prendre le temps.

## Où passe le temps de v32sim : --time-breakdown

`--time-breakdown` mesure v32sim lui-même. À la fin de l'exécution, il indique combien de microsecondes du temps de *votre* machine a pris chaque trame, réparties entre les parties de la console simulée :

```sh
$ v32sim -r -q --fast --max-frames=3000 --input='START@30,A@60-2990' \
    --time-breakdown --frame-log=flog.csv bin/scroller.v32 </dev/null
```

```text
[time] 2999 frames (first 0 skipped); v32sim's own wall-clock time per frame, microseconds (relative: not the DesktopEmulator's)
[time]                  mean        p95        max      share
[time] cpu_us           94.5      128.6      234.9       4.2%
[time] gpu_us         2166.4       11.9   614363.9      95.7%
[time] spu_us            1.6        2.5       21.2       0.1%
[time] output_us         0.3        0.3       15.0       0.0%
[time] sleep_us          0.0        0.1        0.3
[time] work_us        2262.8      141.7   614443.0
[time] late_us           0.0        0.0        0.0
```

| Ligne | Ce que c'est |
|---|---|
| `cpu_us` | l'exécution des instructions du programme |
| `gpu_us` | l'exécution des commandes du GPU et la peinture du tampon d'image |
| `spu_us` | la puce sonore (v32sim n'a pas d'audio en direct ; c'est la tenue de son état et, avec `--audio`, le mixage des échantillons) |
| `output_us` | l'écriture des fichiers de sortie : statistiques de trames, traces, captures d'écran |
| `sleep_us` | l'attente de la fin du temps de la trame (0 avec `--fast`) |
| `work_us` | tout sauf l'attente : le coût réel de la trame |
| `late_us` | le retard avec lequel une trame s'est terminée après la fin de son temps (seulement en temps réel) |

Ce sont des temps sur votre machine, pas sur la console : ils ne disent rien de la capacité du jeu à tenir dans son budget (c'est le chapitre 13), et ils changent d'une exécution à l'autre.

Le GPU prend 96 % du temps. Pourtant, son 95e centile est de 12 microsecondes : presque chaque trame ne lui coûte rien, et quelques-unes lui coûtent énormément. `--frame-log=FILE` contient les chiffres de chaque trame, avec les mêmes colonnes ; trié selon `gpu_us` :

```sh
$ sort -t, -k3,3nr flog.csv | head -4
2408,74.3,614363.9,1.7,3.1,0.2,614443.0,0.0
2678,136.5,600386.8,2.0,2.3,0.2,600527.6,0.0
270,98.3,559207.1,1.4,2.6,0.1,559309.3,0.0
2116,91.1,527828.3,1.1,2.9,0.2,527923.3,0.0
$ awk -F, 'NR > 1 && $3 > 100000' flog.csv | wc -l
13
```

Treize trames sur 3000 ont pris chacune plus d'un dixième de seconde de temps GPU, et ensemble elles représentent presque toute l'exécution.

## La peinture, différée

La raison tient à la façon dont v32sim peint. Rien ne lit le tampon d'image pendant qu'un jeu tourne : seuls une capture d'écran ou un état sauvegardé ont besoin des pixels. v32sim ne peint donc pas une commande de dessin au moment où le programme l'émet. Il la compte (les compteurs du chapitre 13 sont toujours exacts), la met en file, et peint la file quand les pixels sont nécessaires. Un effacement de l'écran avec une couleur opaque rend invisible tout ce qui a été mis en file avant lui : la file est donc vidée à cet endroit sans rien peindre. Un jeu qui efface l'écran à chaque trame n'est peint que lorsque vous prenez une capture d'écran.

Starfall n'efface jamais : il peint son champ d'étoiles sur tout l'écran à la place. Ses dessins s'accumulent dans la file, et quand 16 384 d'entre eux attendent, v32sim les peint tous d'un coup. À environ 80 dessins par trame, cela arrive toutes les 200 trames environ, et à chaque fois il peint 16 384 dessins, dont deux en plein écran pour chaque trame. Ce sont les treize trames lentes.

`--gpu-eager` désactive la file et peint chaque commande au moment où elle est émise, comme le fait la console :

```text
[time] cpu_us          113.0      160.5      420.6       4.9%
[time] gpu_us         2202.0     2508.6     4146.7      95.0%
```

Le même total, réparti uniformément : le travail est le même, et l'exécution prend à peu près autant de temps (7,4 secondes). `--gpu-eager` donne les mêmes images ; il existe pour servir de point de comparaison, et pour mesurer la peinture elle-même. Pour un jeu qui efface son écran, la peinture différée est la grande économie ; pour Starfall, il y en a une plus grande.

## Turbo

`--turbo` est un `--fast` augmenté de deux raccourcis, pour les exécutions où personne ne regarde les pixels ni l'horloge. `--turbo=report` dit ce qu'ils ont sauté :

```sh
$ time v32sim -r -q --turbo=report --max-frames=3000 --input='START@30,A@60-2990' bin/scroller.v32 </dev/null
[turbo] fast-forwarded 0 spin-loop cycles, dropped 212992 queued GPU draws
real    0m0.37s
```

De 7 secondes à 0,37. Les raccourcis :

- **Une file du GPU pleine est abandonnée, pas peinte.** Quand les 16 384 dessins s'accumulent, turbo jette les plus anciens au lieu de les peindre. Le programme ne peut pas s'en apercevoir : les compteurs de dessins, le budget de pixels, la console texte et les traces du GPU fonctionnent tous à partir des commandes, pas des pixels. Seuls une capture d'écran ou un état sauvegardé peuvent montrer la différence, et ils avertissent quand c'est possible :

  ```text
  [screenshot] warning: --turbo skipped 212992 draws that did not fit the pending queue; the picture may be incomplete
  [screenshot] frame 2900: wrote tshot.png
  ```

  Ici, l'image est malgré tout complète (elle est identique octet par octet à celle de `--fast`), parce que Starfall peint tout son écran à chaque trame. Dans un programme qui dessine une fois puis laisse l'image, les dessins abandonnés manqueraient.

- **Les boucles d'attente active sont accélérées.** Un programme qui attend la trame suivante en interrogeant en boucle (en lisant `TIM_FrameCounter` ou un bouton) brûle le reste de ses 250 000 cycles, un tour de boucle à la fois. Quand turbo voit une boucle se répéter à l'identique (les mêmes registres, rien d'écrit qui change quoi que ce soit, aucun port écrit, rien de volatil lu), il saute des tours entiers d'un coup et exécute réellement les derniers. Le compteur de cycles et les comptes d'instructions avancent comme si chaque tour avait été exécuté, et la trame se termine sur la même instruction. Starfall termine ses trames par `wait` : il n'y avait donc rien à sauter (`0 spin-loop cycles`). Une cartouche issue du compilateur C d'origine, dont le `end_frame()` est un `wait`, n'en a pas non plus ; c'est un programme avec sa propre boucle d'interrogation qui y gagne le plus.

L'accélération est désactivée dès que quelque chose observe les instructions une à une (points d'arrêt, points de surveillance, pas à pas, le profileur du chapitre 13, `-v`) : turbo ne les fausse donc jamais. L'horloge n'est jamais touchée : le compteur de trames, le compteur de cycles, la date et l'heure avancent comme dans une exécution normale.

## Les mêmes résultats, quel que soit le mode

Aucune de ces options n'a le droit de changer ce que calcule le programme, et c'est facile à vérifier. Les huit derniers mots de RAM après 3000 trames, en turbo et en fast (`--dump=8`, chapitre 9) :

```sh
$ v32sim -r -q --turbo --max-frames=3000 --input='START@30,A@60-2990' --dump=8 bin/scroller.v32 </dev/null | tr '\n' ' '
1 -1 2999 3700 1 1 0 0
$ v32sim -r -q --fast --max-frames=3000 --input='START@30,A@60-2990' --dump=8 bin/scroller.v32 </dev/null | tr '\n' ' '
1 -1 2999 3700 1 1 0 0
```

La même RAM : l'état de Starfall (1, en jeu), son propre compte de trames (2999), le score (3700), une vie restante, le niveau 1. Les captures d'écran à la trame 250 prises en temps réel, avec `--fast`, avec `--fast --gpu-eager` et avec `--turbo` sont des fichiers identiques, et les statistiques de trames aussi. Les exécutions sont reproductibles (chapitre 12) : toute différence serait donc un bogue de v32sim ; les tests de turbo du projet vérifient exactement cela.

Même l'horloge ne distingue pas les modes. La date et l'heure de la console partent de l'horloge de votre ordinateur (ou de `--fixed-clock`, chapitre 9), puis avancent avec les trames, 60 par seconde, dans tous les modes : une exécution de 3000 trames voit passer 50 secondes, qu'elle ait pris 50 secondes, 7 ou 0,37.

## Choisir un mode

```mermaid
flowchart TD
    q1{Quelque chose hors de v32sim<br/>a-t-il besoin du rythme de la console ?<br/>une personne qui tape, un client TCP,<br/>un hôte v32dev externe} -->|oui| rt[temps réel<br/>ou --frame-us=N]
    q1 -->|non| q2{Avez-vous besoin de captures<br/>d'écran toutes complètes, ou<br/>mesurez-vous la peinture ?}
    q2 -->|non| turbo[--turbo]
    q2 -->|oui| q3{Comparaison avec<br/>la peinture immédiate ?}
    q3 -->|non| fast[--fast]
    q3 -->|oui| eager[--fast --gpu-eager]
```

En pratique : `--fast` pour les tests qui prennent des captures d'écran, `--turbo` pour les longues exécutions qui vérifient la RAM, les compteurs ou le code de sortie, le temps réel seulement quand une personne ou un autre programme se trouve à l'autre bout. Les tests du chapitre 12 utilisent `--fast` parce que certains comparent des captures d'écran ; le test de fumée pourrait utiliser `--turbo`.

## Résumé

| Pour... | Utilisez |
|---|---|
| tourner à la vitesse de la console | rien (c'est le défaut), dans les sessions aussi |
| tourner plus lentement ou plus vite que la console | `--frame-us=N` (microsecondes par trame ; 16666 est le temps réel) |
| tourner aussi vite que possible | `--fast` (`--frame-us=0`) |
| sauter en plus le travail que personne ne voit | `--turbo`, `--turbo=report` |
| peindre chaque commande immédiatement | `--gpu-eager` |
| voir où passe le temps de v32sim | `--time-breakdown`, `--frame-log=FILE` |
| vérifier qu'un mode n'a rien changé | `--dump=N` ou des captures d'écran, comparés entre deux exécutions |

Le chapitre 15 porte sur la carte mémoire : les fichiers de carte, un meilleur score qui survit à l'extinction, et v32dev, qui permet à une cartouche d'accéder aux fichiers et aux terminaux de l'ordinateur sur lequel elle tourne.

---

← [13. Performances](13-performance.fr.md) · [Index](README.fr.md) · [15. La carte mémoire et v32dev](15-the-memory-card-and-v32dev.fr.md) →
