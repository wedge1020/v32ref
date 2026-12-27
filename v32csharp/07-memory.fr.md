[English](07-memory.md) | [Español](07-memory.es.md) | **Français**

# 7. Mémoire

En .NET, vous allouez et le ramasse-miettes fait le reste. Sur Vircon32, vous avez 4 millions de mots de RAM, 250 000 cycles par image et pas de système d'exploitation, et vous choisissez, au moment où v32csharp compile le programme, comment les objets sont libérés : à la main, en bloc ou avec un ramasse-miettes. Ce chapitre décrit les trois modes, montre ce qui alloue sans en avoir l'air et mesure le coût de chaque chose. L'unité est le mot de 32 bits.

Les programmes sont dans [examples/ch07-memory/](examples/ch07-memory/). Ils mesurent avec `v32.HeapUsed()`, le nombre de mots occupés sur le tas, et `Time.CycleCounter()`, les cycles écoulés depuis le début de l'image. Les chiffres viennent de la version sans optimiseur ; avec lui, les nombres de cycles sont un peu plus bas.

## Sommaire

- [Les trois modes](#les-trois-modes)
- [Ce qui alloue](#ce-qui-alloue)
  - [Une List qui grandit](#une-list-qui-grandit)
- [malloc : libérez vous-même](#malloc--libérez-vous-même)
  - [Ce que libère Delete](#ce-que-libère-delete)
  - [Ce que coûte Delete](#ce-que-coûte-delete)
- [arena : libérer en bloc](#arena--libérer-en-bloc)
- [gc : un ramasse-miettes](#gc--un-ramasse-miettes)
  - [Ce que coûte une collecte](#ce-que-coûte-une-collecte)
- [Un programme, trois modes](#un-programme-trois-modes)
- [Manquer de mémoire](#manquer-de-mémoire)
- [Quel mode pour quel jeu](#quel-mode-pour-quel-jeu)

## Les trois modes

| Option | Les objets sont libérés | `v32.Delete` | Tas |
|---|---|---|---|
| `--alloc=malloc` (par défaut) | quand vous appelez `v32.Delete` | libère | celui de la bibliothèque C |
| `--alloc=arena` | tous ceux créés depuis une marque, par `v32.ArenaRelease` | ne libère pas (il appelle quand même `Dispose`) | un bloc |
| `--alloc=gc` | quand plus rien ne les référence | libère tout de suite | un bloc, avec un ramasse-miettes |

`--heap-words=N` fixe la taille de l'arène ou du tas du ramasse-miettes ; par défaut, c'est toute la mémoire libre moins 131 072 mots gardés pour la bibliothèque C. Le mode est aussi un symbole du préprocesseur, `V32CSHARP_MALLOC`, `V32CSHARP_ARENA` ou `V32CSHARP_GC` : un même source peut donc faire ce qu'il faut dans chacun.

Les champs statiques et les variables locales de types valeur ne sont pas sur le tas : un `int` ou un `struct` à ces endroits ne coûte rien à « libérer ».

## Ce qui alloue

`new` alloue, et plusieurs choses qui ne disent pas `new` aussi : la concaténation de chaînes, l'interpolation, la mise en boîte d'une valeur dans un `object` (boxing), une lambda qui capture une variable locale, `params`, un deuxième gestionnaire sur un événement. [costs.cs](examples/ch07-memory/costs.cs) fait chacune 100 fois et divise.

| Opération | Mots : malloc | arena | gc | Cycles : malloc | arena | gc |
|---|---|---|---|---|---|---|
| `new Bullet()` (4 float, 1 bool) | 6 | 6 | 8 | 257 | 81 | 160 |
| `new int[16]` | 20 | 20 | 22 | 315 | 120 | 199 |
| `"enemy: " + name` | 17 | 17 | 19 | 384 | 189 | 268 |
| `$"HP {hp}"` | 10 | 10 | 12 | 1084 | 1055 | 1134 |
| `$"{name} HP {hp}/100"` | 20 | 20 | 22 | 1628 | 1599 | 1678 |
| `name.Substring(1)` | 9 | 9 | 11 | 376 | 181 | 260 |
| `object box = hp` | 2 | 2 | 4 | 251 | 74 | 153 |
| lambda qui ne capture rien | 0 | 0 | 0 | 11 | 11 | 11 |
| lambda qui capture une variable locale | 4 | 3 | 7 | 475 | 121 | 288 |
| méthode comme délégué (`scaler.Apply`) | 0 | 0 | 0 | 11 | 11 | 11 |
| lambda qui ne lit qu'un champ de `this` | 0 | 0 | 0 | 30 | 30 | 30 |
| deuxième `+=` sur un événement, puis `-=` | 5 | 5 | 7 | 1203 | 1359 | 1447 |
| appel avec `params` (3 valeurs) | 7 | 7 | 9 | 326 | 131 | 210 |
| `Video.Print(0, 340, $"HP {hp}")` | 0 | 0 | 0 | 1352 | 1356 | 1356 |

![costs.cs avec --alloc=malloc](images/ch07-costs.png)

- Un objet occupe un mot pour son type plus un par champ. Un tableau a 4 mots devant ses éléments, et une chaîne a 5 mots en plus de ses caractères. Le ramasse-miettes ajoute 2 mots à chaque bloc. Avec malloc, la bibliothèque C garde aussi un en-tête par bloc, que `HeapUsed` ne compte pas.
- **Le texte passé directement à `Video.Print` ou `Console.Write` ne coûte rien sur le tas** : une chaîne interpolée, même suivie de `+ "x"`, et le `ToString()` d'un nombre ou d'une valeur d'énumération. Il est construit dans une zone temporaire réutilisée : dessiner `$"Score: {score}"` à chaque image est donc sûr dans tous les modes. Rangez la même chaîne dans un champ et c'est un objet du tas. La zone temporaire (16 384 mots) est prise à la bibliothèque C la première fois qu'elle sert.
- C'est l'interpolation qui coûte cher en temps : de 1 000 à 1 700 cycles. Construisez la chaîne de l'affichage quand la valeur change, ou imprimez-la directement.
- Une lambda est gratuite sauf si elle capture une **variable locale** ou un paramètre. Le délégué qu'elle crée n'est pas un objet : avec malloc, ce qu'elle a capturé ne peut pas être libéré. Créez de telles lambdas une fois, pas à chaque image.
- `foreach` sur un tableau, une `List` ou un `Dictionary` n'alloue rien. Appeler un itérateur alloue une fois (10 mots pour un très petit), et ses pas n'allouent rien.

`s += "ab"` dix fois laisse 153 mots derrière lui : chaque pas crée une chaîne neuve plus longue et garde les anciennes. v32csharp avertit quand une chaîne créée dans une boucle n'est jamais libérée :

```text
warn.cs:2: warning: this string is allocated in a loop and never freed (-Wno-alloc)
warn.cs:2: note: with --alloc=malloc (the default) nothing frees it: pass it straight to Console.Write or Video.Print (which use scratch space), free it with v32.Delete, or use --alloc=gc or --alloc=arena
```

> [!NOTE]
> Lisez `v32.HeapUsed()` dans une variable avant de le mettre dans une chaîne interpolée. Pendant que le texte se construit, son tampon peut lui aussi être sur le tas.

### Une List qui grandit

Une `List<T>` commence avec de la place pour 4 et double quand elle est pleine, en recopiant tout. [grow.cs](examples/ch07-memory/grow.cs) ajoute 200 nombres à une liste neuve et à une liste créée avec `new List<int>(200)` :

```text
200 Adds             grows  words  cycles  worst Add
new List<int>()          6    252   44206       9703
new List<int>(200)       0      0   22819         65
```

C'est avec malloc. L'arène ne peut pas rendre les anciens tampons : la liste qui grandit y a donc utilisé 528 mots. La liste à la capacité fixée prend la moitié du temps, et aucun de ses `Add` ne coûte plus de 65 cycles. Donnez à une liste la capacité dont elle aura besoin.

## malloc : libérez vous-même

Dans le mode par défaut, chaque objet vit jusqu'à ce que vous appeliez `v32.Delete`, ou jusqu'à l'extinction de la console.

### Ce que libère Delete

`v32.Delete(x)` appelle `Dispose()` si `x` est `IDisposable`, puis libère `x`. `v32.Free(x)` ne fait que libérer.

| Vous supprimez | Ce qui est libéré | Ce qui ne l'est pas |
|---|---|---|
| un objet | l'objet | ce que ses champs référencent |
| un tableau | le tableau | les objets qu'il contient |
| une `List`, un `Dictionary`, une `Queue`, une `Stack` | la collection et son stockage | les éléments |
| un `StringBuilder` | le constructeur et son tampon | |
| une chaîne | la chaîne | (un littéral est laissé tel quel) |

`using var sb = new StringBuilder();` n'appelle que `Dispose()` : le tampon disparaît, et les 3 mots du constructeur restent.

Trois erreurs à éviter, que la console ne signalera pas : utiliser un objet après l'avoir supprimé (ses mots seront redistribués), le supprimer deux fois, et supprimer une chaîne qu'autre chose détient encore. Une méthode de chaîne qui ne change rien renvoie la **même** chaîne, comme en .NET : après `var t = s.Substring(0);`, `t` et `s` sont un seul objet, et supprimer `t` supprime `s`.

### Ce que coûte Delete

`v32.Delete` coûte environ 300 cycles, à peu près autant que `new`, quel que soit le nombre d'objets sur le tas. [delete.cs](examples/ch07-memory/delete.cs) crée et supprime un petit objet pendant que d'autres sont vivants :

```text
live objects     new    Delete
           0     262       455
         100     281       295
         500     281       295
        1000     281       295
        2000     281       295
```

La première suppression d'un programme coûte un peu plus, une seule fois. Cent objets créés et supprimés dans une image en consomment environ un quart : libérer les choses à mesure qu'elles meurent pendant la partie convient donc. Une [réserve](06-classes-and-collections.fr.md#une-réserve-générique) coûte encore moins, puisqu'elle n'alloue ni ne libère.

## arena : libérer en bloc

Avec `--alloc=arena`, tout vient d'un seul bloc, un objet après l'autre, ce qui est la manière la plus rapide d'allouer. Rien n'est libéré isolément. `v32.ArenaMark()` retient où en est l'arène, et `v32.ArenaRelease(mark)` libère tout ce qui a été alloué depuis, en une fois, quel que soit le nombre d'objets. [arena.cs](examples/ch07-memory/arena.cs) :

```csharp
static void Frame(int frame)
{
    int mark = v32.ArenaMark();
    var particles = new List<Particle>();
    for (int i = 0; i < 10; i++)
        particles.Add(new Particle { X = i, Y = frame });
    Console.WriteLine($"  frame {frame}: {v32.HeapUsed()} words in use");
    v32.ArenaRelease(mark);
}
```

```text
level loaded: 315 words in use
  frame 1: 388 words in use
  frame 2: 388 words in use
  frame 3: 388 words in use
between frames: 315 words in use
level over: 11 words in use
history holds 99,99,99,99,99,99,99,99
```

Une marque au début d'un niveau et une au début d'une image suffisent à la plupart des jeux. Une libération n'appelle pas `Dispose()`.

> [!WARNING]
> La libération emporte tout ce qui est plus récent que la marque, y compris ce qu'un objet **plus ancien** a obtenu après elle. La dernière ligne ci-dessus est cette erreur : `history` est une liste créée avant la marque, elle a grandi après, et son nouveau stockage a été libéré puis réutilisé.
>
> ```csharp
> int inside = v32.ArenaMark();
> for (int i = 0; i < 8; i++) history.Add(i);       // the list grows: new storage
> v32.ArenaRelease(inside);                          // and it is gone
> var other = new int[16];
> for (int i = 0; i < 16; i++) other[i] = 99;        // the same words
> ```
>
> Donnez aux collections de longue durée leur capacité avant la première marque, et ne rangez pas de nouvelles chaînes ni de nouveaux objets dans des champs de longue durée entre une marque et sa libération.

## gc : un ramasse-miettes

Avec `--alloc=gc`, un ramasse-miettes par marquage et balayage libère ce que plus rien ne référence : vous écrivez du C# comme d'habitude. Il s'exécute au cours d'une allocation, quand les mots alloués depuis le dernier passage dépassent `--gc-threshold` (un quart du tas par défaut) ou quand le tas n'a plus de place, et quand vous appelez `v32.GCCollect()`. Il cherche les références dans les champs statiques, sur la pile et dans les registres, et il est conservateur : un nombre qui ressemble par hasard à l'adresse d'un objet garde cet objet en vie. Il n'appelle pas `Dispose()`.

### Ce que coûte une collecte

[collect.cs](examples/ch07-memory/collect.cs) chronomètre une collecte avec différentes choses vivantes :

```text
live on the heap                     words    cycles
nothing                                  0      2209
100 objects with a reference           500     12274
1000 objects with a reference         5005    102423
4000 objects with a reference        20005    402423
1000 objects with none, in array      6011     66587
one int[100000]                     100016      2519
1000 dead objects: 5010 words -> 10, 59315 cycles
```

- Comptez environ **100 cycles par objet vivant** qui contient des références. 1 000 d'entre eux font moins d'une demi-image ; 4 000, plus d'une image et demie.
- Les chaînes, les tableaux de nombres et les objets sans champ de référence sont conservés mais jamais lus : une grande carte ou une grande table ne coûte presque rien.
- Les objets morts coûtent aussi, lors du balayage : environ 60 cycles chacun ici.

Une collecte qui ne tient pas dans ce qui reste de l'image, c'est une image perdue. `v32.GCIdle(words)` ne collecte que si au moins autant de mots ont été alloués depuis la dernière fois, et dit s'il l'a fait : appelez-le là où une pause ne se voit pas, sur un fondu, un menu ou un changement de niveau, et la collecte automatique arrivera rarement.

```csharp
v32.GCIdle(20000);      // at the end of a level
```

`v32.GCCount()` compte les collectes faites jusque-là.

## Un programme, trois modes

[waves.cs](examples/ch07-memory/waves.cs) livre 100 vagues. Chaque vague crée une liste de 50 ennemis nommés, additionne leurs points de vie et l'abandonne. Un seul source sert les trois modes :

```csharp
#if V32CSHARP_ARENA && !LEAK
            int mark = v32.ArenaMark();
#endif
            total += Fight(wave);
#if V32CSHARP_ARENA && !LEAK
            v32.ArenaRelease(mark);
#endif
```

et, à la fin de `Fight` :

```csharp
#if V32CSHARP_MALLOC && !LEAK
        foreach (Enemy e in enemies)
        {
            v32.Delete(e.Name);
            v32.Delete(e);
        }
        v32.Delete(enemies);
#endif
```

`-DLEAK` retire la libération. La version gc utilise `--gc-threshold=20000` pour que des collectes aient lieu pendant l'exécution.

```sh
$ v32csharp waves.cs --gc-threshold=20000 -o obj/waves.vbin --rom-xml=obj/waves.xml && ./Make.sh
$ v32csharp waves.cs --alloc=arena -o obj/waves.vbin --rom-xml=obj/waves.xml && ./Make.sh
$ v32csharp waves.cs --alloc=gc --gc-threshold=20000 -o obj/waves.vbin --rom-xml=obj/waves.xml && ./Make.sh
```

| Version | Tas après la vague 100 (mots) | Cycles d'une vague, en général | Pire vague | Collectes |
|---|---|---|---|---|
| malloc, avec suppressions | 16 384 (la zone temporaire) | environ 135 000 | 153 795 | |
| malloc, `-DLEAK` | 108 608 et en hausse | croît à partir de 106 000 | 299 130 | |
| arena, avec libérations | 0 | environ 80 000 | 86 492 | |
| arena, `-DLEAK` | 98 300 et en hausse | environ 80 000 | 86 467 | |
| gc | monte et descend, environ 20 000 au plus | de 90 000 à 135 000 | 232 293 | 5 |

L'arène est la plus rapide et la plus simple à réussir ici, parce que rien ne survit à sa vague. Supprimer un par un coûte par vague plus d'une fois et demie autant, mais reste constant de vague en vague et tient largement dans une image. Le ramasse-miettes ne demande aucun code et le paie de temps en temps par une vague inégale. Oublier de supprimer est le pire : le tas grandit sans arrêt, et la même vague prend de plus en plus de temps, jusqu'à ne plus tenir dans une image.

## Manquer de mémoire

Quand il n'y a plus de mémoire, le programme s'arrête :

```sh
$ v32csharp waves.cs --alloc=arena --heap-words=4096 -DLEAK -o obj/waves.vbin --rom-xml=obj/waves.xml && ./Make.sh
```

```text
after wave    heap words
         1           937
Out of memory
Press any key to continue
```

`--heap-words` accepte de 1 024 à 3 000 000. Pour guetter une fuite pendant le développement, affichez `v32.HeapUsed()` dans un coin de l'écran : dans un jeu en ordre, il revient à la même valeur chaque fois que vous revenez au même endroit.

## Quel mode pour quel jeu

| Votre jeu | Mode | Comment |
|---|---|---|
| Distribution fixe : Pong, Snake, un casse-tête | malloc (par défaut) | tout créer au chargement ; imprimer l'affichage directement ; ne rien supprimer |
| Beaucoup de choses éphémères : un jeu de tir | malloc | des réserves pour les balles, les ennemis et les étincelles ; `v32.Delete` pour le reste, au moment où vous l'abandonnez |
| Des niveaux ou des scènes que l'on jette entiers | arena | une marque au début d'un niveau, une libération à la fin ; une seconde marque par image si vous avez besoin d'objets temporaires |
| Beaucoup de chaînes et d'objets aux durées de vie mêlées : un RPG, une aventure textuelle | gc | garder peu d'objets vivants avec des références ; `GCIdle` sur les fondus et les menus |
| Un outil ou un programme d'essai | gc | aucun code pour la mémoire |

Quel que soit le mode, un jeu qui n'alloue rien pendant la partie n'a aucun problème de mémoire.

---

← [6. Classes et collections](06-classes-and-collections.fr.md) · [Index](README.fr.md) · [8. Boucle de jeu et scènes](08-game-loop-and-scenes.fr.md) →
