[English](15-the-memory-card-and-v32dev.md) | [Español](15-the-memory-card-and-v32dev.es.md) | **Français**

# 15. La carte mémoire et v32dev

La carte mémoire est la seule partie d'une Vircon32 qui survit à une mise hors tension : 262 144 mots qu'un jeu peut lire et écrire comme de la RAM, à `0x30000000`, quand une carte est insérée. Les jeux y conservent leurs meilleurs scores et leurs parties sauvegardées. Le projet v32io lui a trouvé un second usage : **v32dev** transforme la fin de la carte en boîte aux lettres par laquelle une cartouche dialogue avec des programmes de l'ordinateur qui exécute l'émulateur, ce qui lui permet de lire et d'écrire les fichiers de cet ordinateur et de dialoguer avec un terminal.

Ce chapitre couvre les deux. La première moitié porte sur la carte elle-même : les fichiers de carte, le **Snake** de la série v32as, qui conserve son meilleur score sur la carte, et ce qui se passe quand la carte change sous un jeu en cours d'exécution. La seconde moitié porte sur v32dev, avec une petite cartouche en C, `visits`, et l'hôte v32dev intégré à v32sim.

Les programmes :

- Snake, de la série v32as (`v32as/examples/snake`, compilé comme au chapitre 12). Les sessions qui le concernent se trouvent dans [`examples/card/`](examples/card/) et s'exécutent depuis ce dossier.
- `visits`, dans [`examples/visits/`](examples/visits/) : un programme v32cc qui utilise la bibliothèque v32dev de v32io. Son [`Makefile`](examples/visits/Makefile) le compile ; voir [Compiler visits](#compiler-visits).

## Sommaire

- [Les fichiers de carte](#les-fichiers-de-carte)
- [Le meilleur score de Snake](#le-meilleur-score-de-snake)
- [Changer la carte sous un jeu en cours d'exécution](#changer-la-carte-sous-un-jeu-en-cours-dexécution)
- [Ce qu'est v32dev](#ce-quest-v32dev)
- [Une cartouche qui dialogue avec son ordinateur](#une-cartouche-qui-dialogue-avec-son-ordinateur)
- [Compiler visits](#compiler-visits)
- [L'hôte natif : --v32dev-host](#lhôte-natif----v32dev-host)
- [Ouvrir un canal](#ouvrir-un-canal)
- [Regarder la boîte aux lettres : dev et mailbox](#regarder-la-boîte-aux-lettres--dev-et-mailbox)
- [Laisser le fichier de la carte tranquille : V32DEV_SERVER](#laisser-le-fichier-de-la-carte-tranquille--v32dev_server)
- [Autres hôtes](#autres-hôtes)
- [Résumé](#résumé)

## Les fichiers de carte

Une carte est un fichier : les huit caractères `V32-MEMC`, puis les 262 144 mots de la carte, de quatre octets chacun, octet de poids faible en premier. Cela fait 1 048 584 octets. Une carte vierge ne contient que des zéros après l'en-tête. Le script [`make_card.py`](../v32as/examples/ch14-data/make_card.py) de la série v32as en écrit une :

```sh
$ cd v32sim/examples/card
$ python3 ../../../v32as/examples/ch14-data/make_card.py best500.memc
wrote best500.memc 1048584 bytes
```

`-M FILE` (`--memcfile=FILE`) l'insère. v32sim vérifie l'en-tête et la taille, puis maintient le fichier synchronisé avec la carte comme le fait l'émulateur : une écriture marque sa page de 256 mots, et les pages marquées sont écrites dans le fichier à la fin de chaque trame. Une exécution qui plante conserve tout jusqu'à sa dernière trame complète. Un fichier en lecture seule est chargé avec un avertissement et n'est jamais écrit.

Sans `-M`, il n'y a pas de carte : `MEM_Connected` vaut 0, et lire ou écrire aux adresses de la carte est une erreur du CPU (chapitre 6). Un jeu doit vérifier `MEM_Connected` avant de toucher à la carte.

## Le meilleur score de Snake

Snake conserve deux choses sur la carte : une signature de 20 mots, le texte `V32AS SNAKE` complété par des zéros, pour reconnaître sa propre carte, et son meilleur score dans le mot qui suit, `0x30000014`. Au démarrage, `_load_best` lit le meilleur score sur une carte qui porte la signature ; quand une partie le bat, `_save_best` écrit la signature et le nouveau record.

Le fichier `snake/eat.cmd` du chapitre 12 joue une partie qui marque 10 points. Lancez-le sur la nouvelle carte, puis examinez la carte avec [`best500.cmd`](examples/card/best500.cmd), qui lui donne aussi un meilleur score plus difficile à battre :

```sh
$ v32sim -q --fast -M best500.memc --input='START@10,UP@22-24' \
    -C ../tests/snake/eat.cmd ../../../v32as/examples/snake/bin/snake.v32 </dev/null
$ v32sim -q --fast -M best500.memc ../../../v32as/examples/snake/bin/snake.v32 < best500.cmd
```

```text
&card/s: "V32AS SNAKE"
card_best(0x30000014)/d: 10
card_best(0x30000014)/d: 500
```

Pour les commandes de v32sim, les adresses de la carte sont de la mémoire ordinaire. `label` les nomme, `print` les lit et `set` les écrit, et la modification atteint le fichier à la fin de la trame suivante ; c'est pourquoi le script exécute une trame après le `set`. (`print/s` prend sa valeur comme l'*adresse* d'une chaîne, comme l'a expliqué le chapitre 4 ; la chaîne au début de la carte est donc `&card`, et non `card`.)

Le fichier peut aussi être lu sans v32sim. La signature est le premier mot après l'en-tête ; le meilleur score est le mot 20, à l'octet 8 + 20 × 4 = 88 :

```sh
$ od -A d -t d4 -j 8 -N 96 best500.memc
0000008          86          51          50          65
0000024          83          32          83          78
0000040          65          75          69           0
0000056           0           0           0           0
*
0000088         500           0           0           0
0000104
```

`86 51 50 65` correspond à `V32A`, un caractère par mot. Une nouvelle exécution de Snake avec cette carte démarre avec un meilleur score de 500.

## Changer la carte sous un jeu en cours d'exécution

Le chapitre 8 a présenté `load memc:FILE` et `unload memc` : retirer la carte, ou en insérer une autre, pendant que le jeu tourne. Sur la console, un joueur peut faire de même entre deux parties. Cela vaut la peine d'être testé, car un jeu qui ne lit la carte qu'une seule fois peut se faire piéger.

[`swap.cmd`](examples/card/swap.cmd) démarre Snake sans carte, insère la carte au meilleur score de 500 à la trame 5, après le démarrage, et joue la même partie que précédemment :

```sh
$ cp best500.memc swap.memc
$ v32sim -q --fast --input='START@10,UP@22-24' ../../../v32as/examples/snake/bin/snake.v32 < swap.cmd
```

```text
best(0x0000000E)/d: 0
&card/s: "V32AS SNAKE"
card_best(0x30000014)/d: 500
state(0x0000000A)/d: 2
score(0x0000000D)/d: 10
best(0x0000000E)/d: 10
card_best(0x30000014)/d: 10
```

La partie se termine avec un score de 10, que Snake a pris pour un nouveau record, car le meilleur score qu'il connaissait était le 0 lu au démarrage, quand il n'y avait pas de carte. Il a donc enregistré 10 sur la carte, par-dessus le 500 qui s'y trouvait. **Un meilleur score de 500 est perdu.** Snake ne lit la carte qu'au démarrage, et se fie ensuite à ce qu'il a lu.

La correction est une petite modification de Snake : relire la carte au début de chaque partie (appeler `_load_best` depuis `_new_game`), ou faire en sorte que `_save_best` compare avec le score présent sur la carte avant d'écrire. Le test ci-dessus, avec `expect card_best == 500` à la fin, sert de vérification pour cette correction. Ce genre de bogue n'apparaît jamais quand la carte reste insérée de la mise sous tension à la mise hors tension, ce qui est la façon dont la plupart des tests sont faits.

Le cas inverse, retirer la carte, est sans danger dans Snake : `_save_best` vérifie d'abord `MEM_Connected`, et dans v32sim, `unload memc` le fait passer à faux immédiatement :

```text
v32sim> unload memc
v32sim> print MEM_Connected
0x600/B: FALSE (MEM_Connected)
```

## Ce qu'est v32dev

La console n'a ni fichiers, ni réseau, ni terminal. v32dev, du [projet v32io](https://github.com/wedge1020/v32io), les ajoute sans modifier la console : il réserve les **16 384 derniers mots de la carte mémoire** comme boîte aux lettres, et un programme de l'ordinateur, l'**hôte**, lit et écrit ces mêmes mots. La boîte aux lettres comporte un en-tête et quatre **canaux**. Chaque canal a une partie hôte et une partie cartouche, avec deux anneaux, un pour chaque sens, et quelques mots qui indiquent quel type de périphérique l'hôte y sert (un périphérique de stockage, une ligne série, une socket réseau) et si chaque côté est présent.

```mermaid
flowchart LR
    subgraph console [la cartouche]
        prog[programme<br/>serial.h, storage.h]
    end
    subgraph card [carte mémoire, 16384 derniers mots]
        hdr[en-tête] --- ch0[canal 0<br/>anneaux] --- ch1[canal 1<br/>anneaux] --- ch23[canaux 2, 3]
    end
    subgraph host [l'hôte]
        dev0[série : un terminal,<br/>un fichier, un port TCP]
        dev1[stockage : un fichier<br/>comme disque]
    end
    prog <--> ch0
    prog <--> ch1
    ch0 <--> dev0
    ch1 <--> dev1
```

L'hôte peut être l'une de trois choses : `v32dev.py serve`, un programme Python du projet v32io qui travaille sur le *fichier* de la carte pendant qu'un émulateur tourne ; un émulateur officiel modifié doté d'un serveur intégré ; ou l'**hôte natif** de v32sim, qui travaille directement sur la mémoire de la carte. Ce chapitre utilise le dernier.

Le côté cartouche est une bibliothèque C de v32io, `lib/v32dev/` : `v32dev.h` pour la boîte aux lettres, `storage.h` pour un périphérique de blocs (lire et écrire des secteurs du fichier de l'hôte) et `serial.h` pour un flux de mots (un terminal). Les pages de manuel de la bibliothèque et `docs/v32dev/PROTOCOL.md` dans v32io font référence. Ce chapitre utilise v32io `20261105-dev`.

## Une cartouche qui dialogue avec son ordinateur

[`visits.c`](examples/visits/visits.c) utilise deux canaux. Sur le canal 1, il attend un périphérique de stockage, dans lequel le mot 0 du fichier de l'hôte compte les visites : il le lit, ajoute un, et le réécrit. Sur le canal 0, il attend un périphérique série : il envoie un message d'accueil, puis renvoie chaque mot qu'il reçoit, en majuscules, jusqu'à ce que l'hôte raccroche. L'écran affiche le numéro de la visite et le nombre de lignes renvoyées en écho.

La partie stockage :

```c
    if (storage_wait_ready (&disk, 60))
    {
        count[0] = 0;
        storage_read_words  (&disk, 0, count, 1);
        count[0] = count[0] + 1;
        storage_write_words (&disk, 0, count, 1);
        storage_flush       (&disk);
        visits   = count[0];
    }
```

`storage_wait_ready` termine des trames jusqu'à ce que l'hôte ait répondu (60 au plus ici). Les lectures et les écritures attendent leurs réponses de la même façon : chacune est une requête qui passe par les anneaux, et l'hôte répond à la fin d'une trame. Puis la partie série, une fois par trame :

```c
    while (true)
    {
        draw ();
        end_frame ();
        serial_probe  (&term);
        storage_probe (&disk);
        ...
        c = serial_getc (&term);
        while (c >= 0)
        {
            ...                          // majuscules, compter les lignes
            serial_putc (&term, c);
            c = serial_getc (&term);
        }

        // l'hôte a raccroché, et tout ce qu'il a envoyé a été lu
        hung_up = serial_hup (&term);
    }
```

La bibliothèque veut que `serial_probe` (et `storage_probe`) soit appelé une fois à chaque trame : c'est ainsi qu'elle remarque un hôte qui arrive ou qui part.

## Compiler visits

Les en-têtes doivent se trouver dans le chemin d'inclusion de v32cc. La commande `make sysinstall COMPONENTS=v32dev` de v32io les installe dans le dossier `include` des DevTools, où le Makefile les cherche ; si vous avez plutôt une copie du projet v32io, faites pointer `V32IO` dessus :

```sh
$ cd v32sim/examples/visits
$ make V32IO=~/src/v32io
v32cc -g -I /home/you/src/v32io/lib/v32dev visits.c -o obj/visits.asm --rom-xml obj/visits.xml --no-build-scripts
v32as -g obj/visits.asm
packrom obj/visits.xml -o bin/visits.v32
```

(`make examples` à la racine de v32ref le compile aussi, avec `V32IO` dans l'environnement si les en-têtes ne sont pas installés.) Sans carte, ou avec une carte mais sans hôte, le programme le signale :

![visits sans périphériques : "no storage device on channel 1", "no serial device on channel 0"](images/ch15-visits-nodevices.png)

## L'hôte natif : --v32dev-host

`--v32dev-host=N=SPEC` sert le canal N avec un périphérique propre à v32sim, dès la première trame. Il lui faut une carte (`-M`) qu'il puisse transformer en boîte aux lettres : une carte vierge est formatée la première fois, comme le ferait `v32dev.py format`. Une carte dont les 64 derniers Kio contiennent d'autres données est refusée, sauf si `--v32dev-host-force` est indiqué.

```sh
$ python3 ../../../v32as/examples/ch14-data/make_card.py card.memc
$ v32sim -r -q --fast --max-frames=300 -M card.memc \
    --v32dev-host=0=serial:stdio,in=typed.txt,hangup \
    --v32dev-host=1=storage:disk.bin,create=8 bin/visits.v32 </dev/null
hello from vircon32, visit 1
HELLO THERE
SECOND LINE
$ v32sim -r -q --fast --max-frames=300 -M card.memc \
    --v32dev-host=0=serial:stdio,in=typed.txt,hangup \
    --v32dev-host=1=storage:disk.bin,create=8 bin/visits.v32 </dev/null
hello from vircon32, visit 2
HELLO THERE
SECOND LINE
$ od -A d -t d4 -N 16 disk.bin
0000000           2           0           0           0
0000016
```

![visits après sa troisième exécution : visite numéro 3, 2 lignes renvoyées en écho, l'hôte a raccroché](images/ch15-visits.png)

Le canal 0 est un terminal : ce que le programme écrit va sur la sortie standard (les 8 bits de poids faible de chaque mot), et ce qu'il lit provient de [`typed.txt`](examples/visits/typed.txt) ; `hangup` raccroche une fois le fichier livré, ce qui met fin à la boucle du programme. Le canal 1 est le fichier `disk.bin` utilisé comme disque : `create=8` lui donne une longueur de 8 secteurs s'il n'existe pas encore, et la seconde exécution a retrouvé le compteur de la première.

Les périphériques :

| SPEC | Périphérique |
|---|---|
| `storage:FILE` | le fichier comme périphérique de blocs : secteurs de 128 mots, 4 octets par mot |
| `storage:FILE,bytes` | un octet du fichier par mot, secteurs de 512 mots (pour les fichiers texte) |
| `...,ro` / `...,sector=N` / `...,create=S` | lecture seule ; une autre taille de secteur ; créer le fichier avec S secteurs |
| `serial:stdio` | sortie standard ; entrée depuis l'entrée standard dans une exécution sans surveillance (`-r`), sa fin valant un raccrochage |
| `serial:echo[,hup=N]` | ce que le programme écrit lui revient (raccrocher après N mots) |
| `serial:tcp=PORT` | un port TCP sur 127.0.0.1, pour un client à la fois (`nc 127.0.0.1 PORT`) |
| `...,in=FILE`, `...,out=FILE`, `...,hangup` | ajouts de v32sim : fournir FILE au programme, copier sa sortie dans FILE, raccrocher quand `in=` a été livré |

L'hôte natif répond à la fin de chaque trame, sans aucune horloge en jeu, si bien qu'une exécution avec lui est **reproductible** : la même carte, le même fichier et les mêmes entrées donnent le même résultat, octet pour octet. C'est donc l'hôte à utiliser pour les tests. `save` et `restore` (chapitre 8) conservent aussi son état, files d'attente et compteurs compris.

## Ouvrir un canal

Un canal a deux extrémités, et chacune peut aller et venir : l'hôte peut être redémarré, le programme peut être réinitialisé. Le protocole commence donc chaque conversation sur une base propre. Quand le programme **ouvre** un canal (dans `serial_wait_ready`, la première fois qu'il voit l'hôte prêt), il jette tout ce qui restait dans les anneaux, et le signale à l'hôte en incrémentant son numéro de session. L'hôte, voyant la nouvelle session, jette ce qu'il détenait encore pour l'ancienne.

[`sessions/look.cmd`](examples/visits/sessions/look.cmd) le montre, sur une nouvelle carte. (Dans une session, l'entrée standard est le fichier de commandes ; l'entrée du terminal ne vient donc que de `in=`.)

```sh
$ v32sim -q --fast -M card.memc --v32dev-host=0=serial:stdio,in=typed.txt \
    --v32dev-host=1=storage:disk.bin,create=8 bin/visits.v32 < sessions/look.cmd
```

```text
channel 0: serial (char kind 1), host attached, program closed, session 838860801/0, h2c(head=24 tail=0) c2h(head=0 tail=0) [native]
channel 1: storage (block kind 1), host attached, program closed, session 838860802/0, h2c(head=0 tail=0) c2h(head=0 tail=0) [native]
...
hello from vircon32, visit 1
HELLO THERE
SECOND LINE
channel 0: serial (char kind 1), host attached, program open, session 838860801/1, h2c(head=48 tail=48) c2h(head=53 tail=53) [native]
channel 1: storage (block kind 1), host attached, program open, session 838860802/1, h2c(head=272 tail=272) c2h(head=146 tail=146) [native]
```

Avant la première trame, l'hôte a déjà placé les 24 caractères de `typed.txt` dans l'anneau du canal 0 dirigé vers le programme (`h2c`, head 24, tail 0), mais le programme n'a pas ouvert le canal. Quand il le fait, ces 24 caractères sont jetés, et `in=` est fourni à nouveau pour la nouvelle session : après dix trames, l'hôte a envoyé 48 mots au total, et le programme les a tous lus (head = tail = 48). Du programme, il en a reçu 53 : les 29 du message d'accueil et 24 renvoyés en écho.

Deux conséquences, toutes deux rencontrées lors de l'écriture de `visits` :

> [!IMPORTANT]
> **Les entrées qui arrivent avant que le programme ouvre le canal sont perdues.** `serial:stdio` lit l'entrée standard dès qu'il le peut. Redirigé depuis un fichier, le fichier entier arrive dès la première trame, est jeté quand le programme ouvre le canal, et la fin du fichier provoque un raccrochage :
>
> ```text
> $ v32sim -r -q --fast --max-frames=300 -M card.memc --v32dev-host=0=serial:stdio \
>     --v32dev-host=1=storage:disk.bin bin/visits.v32 < typed.txt
> hello from vircon32, visit 2
> ```
>
> Aucune ligne ne revient. `v32dev.py serve` se comporte de la même façon. Utilisez `in=FILE`, qui est fourni à nouveau à chaque ouverture, ou une personne ou un programme qui envoie ses entrées plus tard (`(sleep 1; cat typed.txt) | v32sim ...` fonctionne, en temps réel).

> [!IMPORTANT]
> **Ne testez un raccrochage qu'une fois que l'hôte a vu l'ouverture.** L'hôte remarque la nouvelle session du programme à la fin de la trame ; dans la trame où le programme ouvre le canal, il voit donc encore l'état de l'ancienne conversation. Une première version de `visits` appelait `serial_hup` juste après `serial_wait_ready`. Dans une exécution avec `hangup` (où l'ancienne conversation s'était terminée par un raccrochage), elle voyait ce raccrochage périmé et s'arrêtait avant que l'hôte ait pu envoyer quoi que ce soit. La boucle ci-dessus appelle `end_frame` avant de lire ou de tester quoi que ce soit.

## Regarder la boîte aux lettres : dev et mailbox

`dev` (ou `dev info`) liste les quatre canaux, une ligne chacun : le type de périphérique, la présence ou non de l'hôte et du programme, les deux numéros de session (hôte/programme) et les indices des anneaux. `mailbox N` montre un canal en détail :

```text
Memory card 'card.memc'
  file    : open, read-write
  saving  : up to date, 6 flushes, 1792 words written
  mailbox : LIVE  emulator heartbeat 11, host area read 11 times, host changed it 0 times
  ch1  block:storage (type 0x01000001)  host ALIVE (beat 12, quiet 0 frames, session 838860802)
      program: open (session 1)   status host [READY ] program [-]
      host->program  head 272 tail 272: 0 words waiting
      program->host  head 146 tail 146: 0 words waiting
      native host: storage 'disk.bin', sector 128 words, 8 sectors, read 2 write 1 flush 1 bad 0
      host descriptor: 80 8 0 F 0 0 0 0
      program request: 0 0 0 0 0 0 0 0
```

La ligne de l'hôte natif compte les requêtes : deux lectures, une écriture, un vidage (*flush*). `storage_read_words` a lu le secteur 0 ; `storage_write_words`, qui ne change qu'un seul mot du secteur, l'a relu afin de réécrire les 127 autres sans les modifier. Le descripteur de l'hôte est la géométrie du périphérique, en hexadécimal : 0x80 = 128 mots par secteur, 8 secteurs, aucun drapeau, 15 secteurs au plus par requête. Les mots en attente dans un anneau sont listés après ces lignes, et aussi sous forme de texte pour un canal série, ce qui est le moyen le plus rapide de voir ce qu'un programme a envoyé mais que l'autre côté n'a pas lu.

Sur une carte qui n'est pas une boîte aux lettres, `mailbox` le signale (`mailbox : none (no v32dev header on the card)`), et `dev` suggère `dev format`. Les autres formes modifient l'hôte pendant que le programme s'exécute :

| Commande | Effet |
|---|---|
| `dev format [force] [N=TYPE ...]` | fait de la carte une boîte aux lettres tout de suite (`force` par-dessus d'autres données), avec des types de canaux pour un hôte externe |
| `dev attach N SPEC` | sert le canal N avec un nouveau périphérique |
| `dev detach N` | retire le périphérique : le programme voit l'hôte partir |
| `dev swap N SPEC` | met un autre périphérique à sa place : le programme voit une nouvelle session, comme un disque changé |

`dev detach` et `dev swap` permettent de vérifier qu'un programme supporte un hôte qui disparaît, ce qui, sur une vraie installation, arrive chaque fois que quelqu'un arrête `v32dev.py`.

## Laisser le fichier de la carte tranquille : V32DEV_SERVER

`--v32dev-host` écrit la boîte aux lettres dans le fichier de la carte, si bien que la carte est ensuite une carte v32dev. L'émulateur modifié du projet v32io a une autre méthode : un serveur qui place la boîte aux lettres en mémoire seulement, configuré par des variables d'environnement. v32sim lit les mêmes variables, si bien qu'une seule configuration sert aux deux :

```sh
$ V32DEV_SERVER=1 V32DEV_CH0=serial:stdio,in=typed.txt,hangup V32DEV_CH1=storage:disk.bin \
    v32sim -r -q --fast --max-frames=200 -M plain.memc bin/visits.v32 </dev/null
hello from vircon32, visit 4
HELLO THERE
SECOND LINE
$ cmp plain.memc plain0.memc && echo "card file unchanged"
card file unchanged
```

(`plain0.memc` est une copie de la carte vierge faite avant l'exécution.) Avec `V32DEV_SERVER`, le programme voit une boîte aux lettres active, mais rien n'en atteint jamais le fichier, et les sauvegardes propres d'un jeu sur le reste de la carte sont écrites comme d'habitude. Les options `--v32dev-host` fonctionnent toujours et l'emportent sur `V32DEV_CHN` pour leur canal. `V32DEV_DISABLE=1` fait l'inverse : la carte reste une carte ordinaire, et aucun hôte ne démarre.

## Autres hôtes

Avec un **hôte externe**, `v32dev.py serve card.memc --ch1 storage:disk.bin` dans un autre terminal, v32sim lit la partie hôte de la boîte aux lettres dans le fichier de la carte au début de chaque trame. Cet hôte entretient un battement de cœur (*heartbeat*) selon l'horloge murale : exécutez donc en temps réel (chapitre 14), et attendez-vous à ce qu'une exécution ne soit pas reproductible : le moment où l'hôte répond dépend du minutage des deux programmes. `--v32dev-doorbell[=MS]` fait que v32sim laisse à l'hôte quelques millisecondes pour répondre à chaque requête immédiatement, plutôt qu'à la trame suivante, pour les programmes qui font beaucoup de petites requêtes. La section *Memory Card and v32dev* du README de v32sim donne les détails. Pour les tests, préférez l'hôte natif.

## Résumé

| Pour... | Utilisez |
|---|---|
| créer une carte vierge | `make_card.py FILE` (`V32-MEMC` + 262 144 mots à zéro) |
| insérer une carte | `-M FILE` ; les modifications atteignent le fichier à la fin de chaque trame |
| lire ou modifier la carte | `label`, `print`, `set` à partir de `0x30000000` ; `od -j 8` sur le fichier |
| changer de carte pendant qu'un jeu tourne | `load memc:FILE`, `unload memc` |
| servir des périphériques v32dev | `-M card --v32dev-host=N=storage:FILE` ou `=serial:stdio\|echo\|tcp=PORT` |
| alimenter un canal série | `in=FILE[,hangup]`, pas une entrée standard redirigée |
| voir la boîte aux lettres | `dev`, `mailbox N` |
| changer de périphérique en cours d'exécution | `dev attach`, `dev detach`, `dev swap` |
| garder v32dev hors du fichier de la carte | `V32DEV_SERVER=1`, `V32DEV_CH0`..`V32DEV_CH3` |

Le chapitre 16 porte sur les aides au langage : ce que v32sim sait des cartouches écrites en Lua et en C, le tas de v32lua, et l'enregistrement de ce qu'un programme envoie au GPU et au SPU.

---

← [14. Vitesse](14-speed.fr.md) · [Index](README.fr.md) · [16. Aides au langage et traces](16-language-aids-and-traces.fr.md) →
