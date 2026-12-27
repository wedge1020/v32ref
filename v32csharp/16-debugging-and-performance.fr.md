[English](16-debugging-and-performance.md) | [Español](16-debugging-and-performance.es.md) | **Français**

# 16. Débogage et performances

Un programme qui s'arrête avec un message, un qui donne une mauvaise réponse et un qui manque des trames demandent des outils différents, et v32sim en a un pour chaque cas. Ce chapitre retrouve la chaîne d'appels derrière une exception, suit un bogue dans le source `.cs` avec le débogueur, lit le C qu'écrit v32csharp, profile le scroller du [chapitre 14](14-tutorial-scroller.fr.md), mesure l'optimiseur et les vérifications, et finit par les deux portes vers ce qu'il y a sous C# : `[Native]` et `v32.Peek`/`v32.Poke`. Les programmes et les fichiers de commandes sont dans [examples/ch16-debugging/](examples/ch16-debugging/).

## Sommaire

- [Trouver où il s'est arrêté](#trouver-où-il-sest-arrêté)
- [Déboguer avec v32sim](#déboguer-avec-v32sim)
  - [Compiler pour le débogueur](#compiler-pour-le-débogueur)
  - [Une mauvaise réponse](#une-mauvaise-réponse)
  - [À l'intérieur d'une méthode](#à-lintérieur-dune-méthode)
- [Lire le C généré](#lire-le-c-généré)
- [Trouver où passe le temps](#trouver-où-passe-le-temps)
  - [Trame par trame](#trame-par-trame)
  - [Fonction par fonction](#fonction-par-fonction)
  - [Essayer un changement](#essayer-un-changement)
- [L'optimiseur](#loptimiseur)
- [Ce que coûtent les vérifications](#ce-que-coûtent-les-vérifications)
- [Appeler du C](#appeler-du-c)
- [Lire et écrire la mémoire](#lire-et-écrire-la-mémoire)

## Trouver où il s'est arrêté

Le message d'une exception non interceptée nomme l'erreur, pas la ligne. [where.cs](examples/ch16-debugging/where.cs) ouvre quatre portes d'une salle, et la deuxième salle dépasse la fin du tableau :

```csharp
static class Program
{
    static int[] doors = new int[4];

    static void Open(int door) => doors[door] = 1;

    static void Enter(int room)
    {
        for (int side = 0; side < 4; side++)
            Open(room + side);
    }

    static void Main()
    {
        Enter(0);
        Console.WriteLine("first room");
        Enter(1);
        Console.WriteLine("second room");
    }
}
```

```text
first room
Unhandled exception. System.IndexOutOfRangeException: Index was outside the boun
ds of the array.
Press any key to continue
```

Toute exception que rien n'intercepte, qu'elle vienne d'un `throw` ou d'une vérification à l'exécution, est affichée par une même fonction de l'environnement d'exécution, `cs_panic_s0`. Un point d'arrêt à cet endroit arrête le programme avec tous ses appelants encore sur la pile. Compilez avec `-g`, et donnez les commandes à v32sim depuis un fichier avec `-C` :

```sh
v32csharp where.cs -g -o obj/where.vbin --rom-xml=obj/where.xml && ./Make.sh
v32sim -q --fast -L src --source --max-frames=200 -C sessions/where.cmd bin/where.v32
```

[sessions/where.cmd](examples/ch16-debugging/sessions/where.cmd) demande la pile d'appels puis regarde les variables de deux cadres :

```text
# stop where the program is about to print its exception, and look at the callers
break cs_panic_s0
continue
bt
frame 3
locals l_door
up
locals l_side
locals l_room
quit
```

```text
[breakpoint] triggered on 0x20000526 (csrt.c:3175 in cs_panic_s0)
#0  cs_panic_s0 (csrt.c:3175)
#1  cs_fail_s0 (csrt.c:2188)  [0x200005DA]
#2  cs_ck (csrt.c:1189)  [0x2000029E]
#3  Program_Open_s0 (where.cs:12)  [0x2000041E]
#4  Program_Enter_s0 (where.cs:17)  [0x2000043E]
#5  Program_Main_s0 (where.cs:24)  [0x2000045C]
#6  main (where.cs:25)  [0x2000051F]
#7  ?? [0x2000000B]
#8  __boot (StubBios.asm:71)  [0x10000008]
#3  Program_Open_s0 (where.cs:12)  [0x2000041E]
12	    static void Open(int door) => doors[door] = 1;
l_door = 4    (int, BP+2)
#4  Program_Enter_s0 (where.cs:17)  [0x2000043E]
17	            Open(room + side);
l_side = 3    (int, BP-1)
l_room = 1    (int, BP+2)
```

Lisez la pile de haut en bas jusqu'à la première ligne à vous : `cs_ck` est la vérification d'indice d'un tableau, et `where.cs:12` est l'accès qui a échoué. La porte 4 a été demandée, par la salle 1, côté 3.

Les noms sont ceux des fonctions C. Une méthode `Open` de la classe `Program` est `Program_Open`, et l'étiquette que lui donne le débogueur se termine par `_s0`. De même, une variable locale ou un paramètre `door` est `l_door`, un champ `Health` est `f_Health`, et un champ statique `total` de `Program` est `Program_s_total`.

## Déboguer avec v32sim

### Compiler pour le débogueur

`-g` enregistre de quelle ligne `.cs` vient chaque instruction, et où vit chaque variable :

```sh
v32csharp blast.cs -g -o obj/blast.vbin --rom-xml=obj/blast.xml && ./Make.sh
```

Le `Make.sh` qu'il écrit construit aussi une jumelle optimisée, `bin/blastOpt.v32`. Déboguez la version normale : l'optimiseur déplace et supprime du code et des variables.

v32sim lit les commandes au clavier à son invite, depuis un fichier avec `-C`, ou sur l'entrée standard. `-q` supprime la bannière et l'écho, `-L src` le fait avancer par lignes de source, `--source` montre la ligne à chaque pas, et `--max-frames` met fin à une session dont le programme tournerait sans fin. Les commandes utilisées ici :

| Commande | Effet |
|---|---|
| `break FILE:LINE`, `break LABEL` | s'arrêter à une ligne du source, ou à une fonction |
| `unbreak N` | retirer le point d'arrêt N |
| `continue` | continuer jusqu'au prochain arrêt |
| `next`, `step` | exécuter une ligne, en passant par-dessus les appels ou en y entrant |
| `finish` | exécuter jusqu'au retour de la fonction courante |
| `bt` | la chaîne des appelants |
| `frame N`, `up`, `down` | choisir l'appelant à examiner |
| `locals NAME` | une variable locale ou un paramètre de ce cadre |
| `print/d NAME` | une variable ; `/d` pour le décimal |
| `x/d ADDRESS COUNT` | des mots de la mémoire |
| `watch NAME != VALUE` | s'arrêter quand une variable globale change |
| `quit` | quitter |

### Une mauvaise réponse

[blast.cs](examples/ch16-debugging/blast.cs) déclenche une bombe qui devrait retirer 10 points à chacun de trois monstres :

```csharp
class Monster
{
    public string Name;
    public int Health;

    public Monster(string name, int health)
    {
        Name = name;
        Health = health;
    }

    public void Hurt(int damage)
    {
        Health -= damage;
    }
}
```

```csharp
static class Program
{
    static int total;

    static void Blast(Monster[] monsters, int damage)
    {
        for (int i = 0; i < monsters.Length - 1; i++)
        {
            monsters[i].Hurt(damage);
            total += damage;
        }
    }

    static void Main()
    {
        var monsters = new[]
        {
            new Monster("bat", 12),
            new Monster("slime", 30),
            new Monster("ghost", 25),
        };
        Blast(monsters, 10);
        foreach (var m in monsters)
            Console.WriteLine($"{m.Name,-6}{m.Health,4}");
        Console.WriteLine($"damage done: {total}");
    }
}
```

![L'écran de la console : bat 2, slime 20, ghost 25, damage done 20](images/ch16-blast.png)

Le fantôme garde ses 25. Soit `Hurt` n'est pas appelée pour lui, soit elle est appelée et ne fait rien. Un point d'arrêt dans la boucle de `Blast` dit lequel des deux. `--break=FILE:LINE` le pose depuis la ligne de commande :

```sh
v32sim -q --fast -L src --source --max-frames=200 --break=blast.cs:35 -C sessions/loop.cmd bin/blast.v32
```

```text
# how often does the body of Blast's loop run?
# (the breakpoint is on the command line: --break=blast.cs:35)
continue
bt
locals l_i
continue
locals l_i
continue
```

```text
[break] 0x2000051B (blast.cs:35 in Program_Blast_s0)
[breakpoint] triggered on 0x2000051B (blast.cs:35 in Program_Blast_s0)
#0  Program_Blast_s0 (blast.cs:35)
#1  Program_Main_s0 (blast.cs:47)  [0x20000570]
#2  main (System.cs:237)  [0x200006A8]
#3  ?? [0x2000000B]
#4  __boot (StubBios.asm:71)  [0x10000008]
l_i = 0    (int, BP-1)
[breakpoint] triggered on 0x2000051B (blast.cs:35 in Program_Blast_s0)
l_i = 1    (int, BP-1)
```

Le troisième `continue` ne s'arrête plus. Le corps s'est exécuté pour `i` valant 0 et 1, pas 2 : la condition dit `monsters.Length - 1`, et devrait dire `monsters.Length`.

### À l'intérieur d'une méthode

Le même programme montre le reste des commandes. [sessions/hurt.cmd](examples/ch16-debugging/sessions/hurt.cmd) s'arrête dans `Hurt`, lit l'objet, revient à l'appelant puis attend que `total` change :

```sh
v32sim -q --fast -L src --source --max-frames=200 -C sessions/hurt.cmd bin/blast.v32
```

```text
# one call of Hurt, by the method's C name: step, look at the object, go back
break Monster_Hurt_s0
continue
next
locals l_damage
locals self
x/d 0x0010000D 3
finish
next
print/d Program_s_total
unbreak 0
watch Program_s_total != 10
continue
bt
quit
```

```text
[breakpoint] triggered on 0x200004D9 (blast.cs:22 in Monster_Hurt_s0)
[next] blast.cs:23 in Monster_Hurt_s0:     }
l_damage = 10    (int, BP+3)
self = 0x0010000D    (ptr, BP+2)
0x0010000D/d: 21
0x0010000E/d: 32
0x0010000F/d: 2
[finish] running until Monster_Hurt_s0 (blast.cs:23) returns
[finish] blast.cs:35 in Program_Blast_s0:             total += damage;
[next] blast.cs:34 in Program_Blast_s0:             monsters[i].Hurt(damage);
Program_s_total(0x0000001F)/d: 10
Watchpoint set: [Program_s_total] != 0x0000000A
[wpoint] triggered: [Program_s_total] != 0x0000000A (current: 0x00000014 vs 0x0000000A)
#0  Program_Blast_s0 (blast.cs:35)
#1  Program_Main_s0 (blast.cs:47)  [0x20000570]
#2  main (System.cs:237)  [0x200006A8]
#3  ?? [0x2000000B]
#4  __boot (StubBios.asm:71)  [0x10000008]
```

`self` est le `this` de C#, l'adresse de l'objet. Ses trois mots sont le type de l'objet, une référence vers le nom et `Health`, 2 : la chauve-souris, après le coup. L'adresse est la même à chaque exécution de ce programme, et un autre programme place ses objets ailleurs : affichez donc d'abord `self`.

## Lire le C généré

`--keep-c` conserve à côté du `.vbin` le C qu'a écrit v32csharp :

```sh
v32csharp blast.cs -g --keep-c -o obj/blast.vbin      # obj/blast.c stays
```

`-o obj/blast.c` écrit le C et s'arrête là. Voici la classe et deux des méthodes :

```c
struct Monster {
    const cs_type *t;
    cs_string * f_Name;
    int f_Health;
};
```

```c
static void Monster_Hurt(Monster * self, int l_damage)
{
#line 22 "blast.cs"
    (self->f_Health = (self->f_Health - l_damage));
}

static void Program_Blast(cs_array * l_monsters, int l_damage)
{
#line 32 "blast.cs"
    {
        int l_i = 0;
        for (; (l_i < (l_monsters->length - 1)); ++l_i) {
#line 34 "blast.cs"
            Monster_Hurt(((Monster * *)(l_monsters + 1))[cs_ck(l_monsters, l_i)], l_damage);
#line 35 "blast.cs"
            (Program_s_total = (Program_s_total + l_damage));
        }
    }
}
```

Une classe est une `struct` dont le premier mot désigne son type, ce que lisent `is` et les appels virtuels. Une méthode est une simple fonction qui reçoit l'objet sous le nom `self`. Un tableau est un en-tête suivi de ses éléments, et `cs_ck` vérifie l'indice en chemin vers l'un d'eux. Les lignes `#line` viennent de `-g`.

Le C montre ce que coûte une ligne de C# : un appel caché, la copie d'une structure, un objet créé là où aucun n'était attendu.

## Trouver où passe le temps

Une trame compte 250 000 cycles ([chapitre 8](08-game-loop-and-scenes.fr.md)). Mesurez avant de changer quoi que ce soit. Le sujet est ici le scroller, compilé avec `-g` et avec `-DGODMODE`, pour que le vaisseau survive à une longue partie scénarisée :

```sh
cd ../scroller
v32csharp scroller.cs Art.cs Level.cs Terrain.cs Actors.cs Ship.cs Enemies.cs World.cs Scenes.cs \
    -g -DGODMODE -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh
```

Le script des appuis sur les boutons est dans [play.txt](examples/ch16-debugging/play.txt). Il traverse les deux niveaux.

### Trame par trame

`--frame-stats=FILE` écrit une ligne par trame, et affiche un résumé à la fin :

```sh
v32sim -r -q --fast --max-frames=4700 --input=@../ch16-debugging/play.txt \
    --frame-stats=frames.csv bin/scroller.v32
```

```text
[frame-stats] 4700 frames (first 0 skipped), csv frames.csv
[frame-stats] cpu: mean 15.74%  p95 28.59%  max 37.48%  frames at 100%: 0
[frame-stats] gpu: mean 37.70%  p95 41.43%  max 41.77%  frames at 100%: 0
```

`frames at 100%` est le chiffre qui compte : chacune de ces trames était en retard. Le CSV dit quelles trames ont coûté cher, et `--input` avec `--screenshot-at` montre ce qu'il y avait alors à l'écran.

### Fonction par fonction

```sh
v32sim -r -q --fast --max-frames=4700 --input=@../ch16-debugging/play.txt \
    --profile-by=function --profile-top=12 bin/scroller.v32
```

```text
# 184970081 instructions executed; hottest functions:
    17058091   9.2%    110 addresses  Level_DrawGround_s0  (from 0x200010E9)
    17036602   9.2%     22 addresses  cs_str_at  (from 0x200008B7)
    14569888   7.9%     16 addresses  cs_ck  (from 0x20000851)
    12459615   6.7%    119 addresses  World_ShotsVersus_Drone_s0  (from 0x20002B9C)
    10326260   5.6%     35 addresses  Box_ctor_new_s0  (from 0x200011CC)
     9736188   5.3%     33 addresses  Actor_get_Box_s0  (from 0x2000123A)
     7546932   4.1%      9 addresses  cs_nz_s0  (from 0x200036A6)
     7225370   3.9%    119 addresses  World_ShotsVersus_Tank_s0  (from 0x20002C72)
     6951268   3.8%    443 addresses  cs_wait_end_s0  (from 0x2000420B)
     6348132   3.4%     21 addresses  Pool_Drone_get_Item_s0  (from 0x20002709)
     5015612   2.7%     17 addresses  Box_ctor_s0  (from 0x200011B0)
     4316256   2.3%     21 addresses  Pool_Shot_get_Item_s0  (from 0x200023C7)
```

Trois choses ressortent :

- **Le dessin du sol.** `Level_DrawGround` lit un caractère d'une chaîne pour chaque tuile à l'écran, et chaque lecture est un appel à `cs_str_at`, qui vérifie la référence (`cs_nz`) et l'indice.
- **Les boîtes de collision.** `Actor_get_Box`, `Box_ctor_new` et `Box_ctor` totalisent 13,6 %. La boucle qui teste les tirs contre les ennemis redemande `shot.Box` pour chaque ennemi.
- **Les vérifications d'indice.** `cs_ck` à elle seule fait 7,9 %.

Une méthode ou une classe générique apparaît une fois pour chaque type avec lequel on l'utilise : `ShotsVersus<T>` donne `ShotsVersus_Drone` et `ShotsVersus_Tank`. La bibliothèque C n'a pas d'étiquettes propres : ses instructions sont comptées sous l'étiquette qui la précède, ici `cs_wait_end_s0`.

### Essayer un changement

Le profil suggère deux changements. Dans `World.ShotsVersus`, construire la boîte du tir une seule fois, hors de la boucle intérieure. Le tir ne bouge pas pendant qu'on essaie les ennemis :

```csharp
Box box = shot.Box;
for (int j = 0; j < enemies.Size; j++)
{
    T enemy = enemies[j];
    if (!enemy.Alive || !box.Overlaps(enemy.Box)) continue;
```

Dans `Level`, garder les lignes en `char[][]`, pour que la lecture d'une tuile soit un accès à un tableau et non un appel :

```csharp
private readonly char[][] rows;

// in the constructor
this.rows = new char[rows.Length][];
for (int i = 0; i < rows.Length; i++) this.rows[i] = rows[i].ToCharArray();

// in DrawGround
char[] line = rows[row];
```

Chacun a été mesuré sur une copie du jeu, sur les trames de partie (60 à 4400) :

| Scroller | cycles en moyenne | 95e centile | pire trame |
|---|---|---|---|
| tel qu'au chapitre 14 | 42 097 | 72 066 | 93 704 (37 %) |
| boîte construite une fois | 40 000 | 63 717 | 78 202 (31 %) |
| boîte une fois et `char[][]` | 38 304 | 61 730 | 76 252 (31 %) |
| la même chose, avec `-O3` | 27 913 | 47 619 | 61 438 (25 %) |

Le premier changement tient en une ligne et retire 15 000 cycles à la pire trame. Le second gagne bien moins que ne le promettait sa place dans le profil, parce que l'indice d'un tableau est vérifié lui aussi. Mesurez chaque changement séparément. Le jeu des exemples garde le code plus simple du chapitre 14 : il a de la marge.

## L'optimiseur

`-O1`, `-O2`, `-O3` et `-Os` font passer l'assembleur par v32opt. Le scroller, compilé de chaque façon :

| Options | cycles en moyenne | 95e centile | pire trame | programme, mots |
|---|---|---|---|---|
| aucune | 42 097 | 72 066 | 93 704 | 22 884 |
| `-O1` | 40 554 | 69 741 | 90 748 | 22 075 |
| `-O2` | 37 129 | 65 043 | 85 772 | 21 577 |
| `-O3` | 33 836 | 60 256 | 80 897 | 22 059 |
| `-Os` | 36 716 | 64 894 | 85 495 | 20 976 |

`-O3` retire 20 % à la moyenne et 14 % à la pire trame : c'est l'option à employer pour un jeu. `-Os` donne le programme le plus petit.

Le `bin/scrollerOpt.v32` que construit `Make.sh` n'est pas la même chose que `-O3` : il passe v32opt sur l'assembleur terminé et fait en moyenne 37 020 cycles. `-O2` et `-O3` donnés à v32csharp écrivent aussi la vérification d'indice dans le code lui-même, à la place de l'appel à `cs_ck`. Pour diffuser la plus rapide, compilez avec `v32csharp -O3` et empaquetez `bin/scroller.v32`.

## Ce que coûtent les vérifications

`--no-bounds-check` omet les vérifications d'indice des tableaux. `--null-checks` ajoute un test à chaque accès à un membre, là où par défaut certains sont laissés au hasard ([chapitre 15](15-saves-and-errors.fr.md)).

| Options | cycles en moyenne | pire trame | programme, mots |
|---|---|---|---|
| aucune | 42 097 | 93 704 | 22 884 |
| `--no-bounds-check` | 36 810 | 85 078 | 22 553 |
| `-O3` | 33 836 | 80 897 | 22 059 |
| `-O3 --no-bounds-check` | 29 928 | 74 448 | 21 493 |
| `--null-checks` | 75 597 | 163 435 | 27 103 |
| `-O3 --null-checks` | 64 350 | 145 914 | 25 458 |

Supprimer les vérifications d'indice fait gagner environ un huitième. Un mauvais indice lit ou écrase alors ce qui se trouve là et le programme continue : ne le faites que pour un jeu parcouru en entier avec les vérifications, et seulement si les trames l'exigent.

`--null-checks` coûte bien plus cher : ce jeu passe de 37 % d'une trame dans le pire cas à 65 %. Développez avec tant que les trames le permettent, et diffusez sans.

## Appeler du C

Une méthode `static extern` marquée `[Native("name")]` appelle la fonction C de ce nom. La fonction doit faire partie du C que compile v32cc, ce qui en pratique désigne la bibliothèque C de Vircon32 et l'environnement d'exécution :

```csharp
static class Clock
{
    [Native("get_time")] public static extern int SecondsToday();
}
```

`int`, `float` et les structures sont passés sous leurs types C, et une référence sous la forme d'un pointeur vers l'objet tel que l'environnement d'exécution le dispose.

## Lire et écrire la mémoire

Vircon32 a un seul espace d'adressage de mots de 32 bits : la RAM à partir de 0, le programme de la cartouche à partir de `0x20000000`. `v32.Peek(address)` lit un mot et `v32.Poke(address, value)` en écrit un :

```csharp
static class Program
{
    static void Main()
    {
        int t = Clock.SecondsToday();
        Console.WriteLine($"time     {t / 3600:D2}:{t / 60 % 60:D2}:{t % 60:D2}");

        const int ProgramRom = 0x20000000;          // where the cartridge's program starts
        Console.WriteLine($"rom      {v32.Peek(ProgramRom):X8}");

        const int Spare = 0x00300000;               // high in RAM: nothing here reaches it
        v32.Poke(Spare, 1234);
        Console.WriteLine($"ram      {v32.Peek(Spare)}");
    }
}
```

```sh
v32csharp native.cs -o obj/native.vbin --rom-xml=obj/native.xml && ./Make.sh
v32sim -r -q --fast --fixed-clock=2026,0,45296 --max-frames=62 bin/native.v32
```

`--fixed-clock` fixe la date et l'heure de la console, pour que l'exécution puisse être répétée :

```text
time     12:34:56
rom      4F600000
ram      1234
Press any key to continue
```

Rien ne vérifie l'adresse. La RAM contient les variables du programme en bas, le tas au-dessus et la pile tout en haut : un `Poke` à une adresse inventée peut donc modifier n'importe lequel d'entre eux. Aucune des deux méthodes n'atteint les ports d'E/S : le chemin vers le matériel, ce sont les classes de `Vircon32`.

← [15. Sauvegardes et erreurs](15-saves-and-errors.fr.md) · [Index](README.fr.md)
