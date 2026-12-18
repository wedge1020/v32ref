[English](02-installing.md) | [Español](02-installing.es.md) | **Français**

# 2. Installation

Ce chapitre installe v32sim, vérifie qu'il trouve un BIOS et qu'il sait exécuter une cartouche. v32sim est un programme unique, sans autre dépendance que GNU readline, et il apporte son propre BIOS : ce chapitre est donc court, et il porte surtout sur des choix qu'il vous sera utile de connaître plus tard (quel BIOS, où vont les scripts d'aide, quelle page de manuel).

Les commandes de compilation, d'installation et de vérification ont été exécutées sous Linux. Les étapes pour macOS, Windows et BSD viennent des fichiers de compilation du projet et de son processus de publication, et sont marquées « non testé » là où je n'ai pas pu les exécuter.

## Sommaire

- [Ce qu'il vous faut](#ce-quil-vous-faut)
- [Option A : une archive zip publiée](#option-a--une-archive-zip-publiée)
- [Option B : compiler depuis les sources](#option-b--compiler-depuis-les-sources)
  - [Avec ou sans flex et bison](#avec-ou-sans-flex-et-bison)
  - [Installer ce que vous avez compilé](#installer-ce-que-vous-avez-compilé)
  - [Linux, macOS, Windows, BSD](#linux-macos-windows-bsd)
- [Quel BIOS](#quel-bios)
- [Les outils qui construisent les cartouches](#les-outils-qui-construisent-les-cartouches)
- [Le mettre dans votre PATH](#le-mettre-dans-votre-path)
- [Le manuel](#le-manuel)
- [Vérifiez votre installation](#vérifiez-votre-installation)
- [Dépannage](#dépannage)

## Ce qu'il vous faut

| | Nécessaire pour | Obligatoire ? |
|---|---|---|
| **v32sim** | tout ce qui est dans cette série | oui |
| **GNU readline** | l'édition de ligne et l'historique de l'invite ; v32sim est lié avec | oui (une bibliothèque d'exécution pour une archive zip ; les fichiers de développement pour compiler) |
| un compilateur C et `make` | compiler depuis les sources | seulement pour l'option B |
| `flex` et `bison` | régénérer les analyseurs de commandes | non : des copies générées sont fournies |
| **un moyen de construire des cartouches** | les exemples : v32as, v32cc, v32lua ou v32cxx, plus le `packrom` officiel | oui, à partir du chapitre 3 |
| `StandardBios.v32` | le BIOS officiel, avec le logo | non : v32sim fournit **StubBios** |
| Python 3 | les scripts d'aide de `tools/` (chapitre 17) | seulement pour ceux-ci |

> [!NOTE]
> Les outils de la communauté s'installent par convention dans un dossier nommé `v32tools`, à côté du dossier `DevTools` officiel : `/usr/local/Vircon32/v32tools` sous Linux et macOS, `C:\Program Files\Vircon32\v32tools` sous Windows. Les archives zip publiées de v32sim et sa cible `sysinstall` suivent cette convention ; rien ne l'impose.

## Option A : une archive zip publiée

Le projet v32sim construit une archive zip par système, nommée `v32sim-<version>-<os>-<arch>.zip` : Linux (`x86_64`, `arm64`, ainsi que `armv7-rpi` et `armv8-rpi` pour le Raspberry Pi), macOS (`x86_64`, `arm64`), OpenBSD et Haiku quand ces compilations réussissent, et une version expérimentale pour Windows `x86_64`. Cherchez `20261207-release`, la version que décrit cette série, sur la [page des versions publiées](https://github.com/wedge1020/v32sim/releases) ; si rien n'y figure pour votre système, passez à l'[option B](#option-b--compiler-depuis-les-sources).

Une archive zip se décompresse directement dans le dossier `v32tools`. Construite ici avec le `make dist` du projet, celle pour Linux contient :

```text
v32sim                          the program (v32sim.exe and the MSYS2 DLLs on Windows)
StubBios.v32                    the bundled BIOS, and its debug file
StubBios.vbin.debug
LICENSE
docs/v32sim/                    README and USAGE (English, Spanish, French), the man pages v32sim.1 .es.1 .fr.1
tools/v32sim/                   the helper scripts (chapter 17)
```

```sh
sudo mkdir -p /usr/local/Vircon32/v32tools
sudo unzip v32sim-<version>-linux-x86_64.zip -d /usr/local/Vircon32/v32tools
```

**Gardez `StubBios.v32` à côté de `v32sim`** : c'est l'un des endroits où v32sim cherche un BIOS ([plus bas](#quel-bios)). Les scripts d'aide trouvent `v32sim` grâce à `$V32SIM` ou à votre `PATH`.

Le programme a besoin de GNU readline à l'exécution. Les notes de version du projet nomment les paquets : `libreadline8` sous Debian et Ubuntu, `readline` sous Fedora, et `brew install readline` sous macOS (la libedit du système n'est pas utilisée). Sous Windows, les DLL nécessaires sont dans l'archive zip ; gardez-les à côté de `v32sim.exe`. Windows, macOS et les BSD n'ont pas été testés ici.

> [!NOTE]
> Sous **macOS**, un programme téléchargé peut être refusé la première fois (« cannot be opened because the developer cannot be verified »). `xattr -d com.apple.quarantine v32sim` retire l'attribut de quarantaine. Non testé sous macOS.

## Option B : compiler depuis les sources

Il vous faut un compilateur C (`gcc` ou `clang`), `make` et les fichiers de développement de GNU readline.

```sh
git clone https://github.com/wedge1020/v32sim
cd v32sim
make                    # écrit bin/v32sim
make test               # facultatif : les vérifications qui n'ont besoin d'aucun autre outil
bin/v32sim --version
```

```text
v32sim 20261207-release
```

`make test` lance les suites qui n'ont besoin que de v32sim lui-même (la ligne de commande, le BIOS fourni, l'hôte v32dev natif) ; sur la machine utilisée pour ce chapitre, il s'est terminé par `cli tests: 184 passed, 0 failed`, les autres suites passant aussi. Le `make check` plus complet demande une chaîne d'outils entière ; il est décrit au chapitre 17.

D'autres cibles qui peuvent vous servir :

| Cible | Ce qu'elle construit |
|---|---|
| `make` | la compilation normale, `-O2` avec optimisation à l'édition de liens quand le compilateur la propose (`make LTO=` la désactive) |
| `make debug` | `-g -O0`, pour déboguer v32sim lui-même |
| `make asan` | avec AddressSanitizer et UBSan |
| `make clean` | supprime `obj/` et le binaire ; lancez-la quand vous passez d'une des trois compilations ci-dessus à une autre, car les objets ne sont pas recompilés quand seules les options changent |
| `make dist` | l'archive zip de l'[option A](#option-a--une-archive-zip-publiée), à partir de ce que vous avez compilé |

> [!IMPORTANT]
> N'ajoutez pas `-ffast-math` ni `-march=native` aux options. Le GPU et les instructions flottantes doivent donner le même dernier bit sur chaque hôte ; ces options y renoncent.

### Avec ou sans flex et bison

v32sim lit ses commandes avec un analyseur lexical et un analyseur syntaxique générés par `flex` et `bison` (deux paires : une pour l'invite, une pour l'assembleur en direct du chapitre 8). Les fichiers C générés sont versionnés, dans `gen/`. Quand `make` trouve `flex` et `bison`, il les régénère ; sinon, il copie `gen/` :

```text
cp gen/parser.h obj/parser.h
cp gen/asm_parser.h obj/asm_parser.h
cp gen/lexer.c obj/lexer.c
cp gen/parser.c obj/parser.c
cp gen/asm_lexer.c obj/asm_lexer.c
```

(C'est le début d'un `make` sur une copie neuve, sans `flex` dans le `PATH`.) Vous n'avez donc besoin de `flex` et `bison` que pour modifier un fichier `.l` ou `.y`, après quoi `make gen` met `gen/` à jour. La grammaire évite les directives propres à une version ; le README du projet indique que les anciens `bison` 2.3 et `flex` 2.5.35 fournis avec macOS fonctionnent. Ici, la compilation a été faite des deux façons : avec flex 2.6.4 compilé depuis son archive publiée et bison 3.8.2, et à partir de `gen/`.

Si vous n'avez pas non plus `make`, `tools/build-nogen.sh [OUT_DIR]` compile tout avec une seule commande `cc` à partir de `gen/` ; les projets qui amorcent leur propre copie de v32sim s'en servent.

### Installer ce que vous avez compilé

| Commande | Où vont les fichiers |
|---|---|
| `make install` | le programme dans `~/bin/` (ou `~/bin/bin.<arch>/` si ce dossier existe) ; le BIOS dans `~/.local/lib/v32sim/bios/` ; les scripts d'aide dans `~/.local/lib/v32sim/tools/` ; la page de manuel dans `~/.local/share/man/man1/v32sim.1.gz` |
| `sudo make sysinstall` | le programme dans `/usr/local/bin/` ; le BIOS dans `/usr/local/Vircon32/v32tools/v32sim/bios/` ; les scripts dans `/usr/local/Vircon32/v32tools/v32sim/tools/` ; la page de manuel dans `/usr/local/share/man/man1/` |
| `sudo make sysinstall PREFIX=/opt/v32 DESTDIR=/tmp/stage` | un autre préfixe, préparé pour l'empaquetage (on peut aussi définir `VROOT` et `MANDIR`) |
| `make install DEST_LANG=es` | la page de manuel espagnole (`es`) ou française (`fr`), installée sous le nom `v32sim.1` pour que `man v32sim` l'affiche |
| `make uninstall`, `sudo make sysuninstall` | les retirent |

`make install` avec un dossier personnel jetable a donné exactement cette arborescence (la liste des scripts est raccourcie) :

```text
~/bin/v32sim
~/.local/lib/v32sim/bios/StubBios.v32
~/.local/lib/v32sim/bios/StubBios.vbin.debug
~/.local/lib/v32sim/tools/v32mkcart.sh
~/.local/lib/v32sim/tools/v32sim-peek.sh
~/.local/lib/v32sim/tools/...
~/.local/share/man/man1/v32sim.1.gz
```

et le programme installé y a trouvé son BIOS sans aucune option.

### Linux, macOS, Windows, BSD

Noms des paquets pour la compilation (non testés ici, à part `gcc`, `make` et readline sur la famille Debian) :

```sh
# Debian, Ubuntu et dérivées
sudo apt install build-essential libreadline-dev
# Fedora et famille Red Hat
sudo dnf install gcc make readline-devel
# Arch
sudo pacman -S base-devel readline
# n'ajoutez flex et bison à l'une de ces listes que si vous allez modifier la grammaire
```

**macOS.** Le Makefile gère la différence entre les bibliothèques de readline (sous macOS, les fonctions d'historique font partie de readline). La libedit du système ne convient pas : installez GNU readline avec Homebrew et indiquez-le, comme le fait le processus de publication du projet :

```sh
brew install readline
make READLINE_PREFIX="$(brew --prefix readline)"
```

Non testé sous macOS.

**Windows.** Le processus de publication du projet construit un `v32sim.exe` expérimental dans l'environnement POSIX de MSYS2 (ni MinGW, ni Visual C++), et livre avec lui les DLL d'exécution de MSYS. Pour le compiler vous-même, ouvrez le shell **MSYS** simple de [MSYS2](https://www.msys2.org/), installez ce que ce processus installe, puis compilez comme sous Linux :

```sh
pacman -S --needed gcc make libreadline-devel ncurses-devel
make
```

Non testé sous Windows. Si vous travaillez dans WSL, suivez plutôt les étapes pour Linux.

**BSD et autres.** Le processus de publication construit les versions OpenBSD et Haiku en compilant directement les sources ; `tools/build-nogen.sh` fait de même avec n'importe quel `cc`. Non testé ici.

## Quel BIOS

Chaque exécution a besoin d'un BIOS. Sans `-B` (`--biosfile`), v32sim prend le premier de ceux-ci qui existe :

1. le fichier désigné par la variable d'environnement **`V32BIOS`** ;
2. le **StandardBios** officiel, là où le paquet de l'émulateur l'installe : `/usr/local/Vircon32/Emulator/Bios/StandardBios.v32` ;
3. le **StubBios.v32** fourni : à côté du programme (une archive zip publiée), dans `../bios/` (le `bin/` d'une copie des sources), dans `~/.local/lib/v32sim/bios/` (`make install`) ou dans `/usr/local/Vircon32/v32tools/v32sim/bios/` (`make sysinstall`).

`-v` (`--verbose`) affiche celui qu'il a chargé, parmi ses autres messages de démarrage :

```sh
$ v32sim -v -q -r -x --fast --max-frames=10 - </dev/null 2>&1 | grep 'BIOS:'
[v32sim] BIOS: /usr/local/Vircon32/v32tools/StubBios.v32
```

(Il s'agit ici de l'archive zip publiée, décompressée dans `/usr/local/Vircon32/v32tools`. Le `-` à la place d'une cartouche signifie « pas de cartouche » : le BIOS tourne seul. Les autres options font de l'exécution une exécution courte, sans invite ; le chapitre 9 les explique.)

Sur une machine sans l'émulateur officiel, v32sim fonctionne donc tout simplement. Sur une machine **avec** l'émulateur, v32sim choisit StandardBios, dont le logo prend environ 250 trames avant que votre cartouche démarre. Les deux sont corrects, et les commandes de tous les chapitres suivants fonctionnent avec l'un comme avec l'autre, mais les numéros de trame des sessions de cette série sont ceux de StubBios. Pour obtenir les mêmes numéros, faites de StubBios celui que v32sim trouve en premier, dans le fichier de démarrage de votre shell :

```sh
export V32BIOS=/usr/local/Vircon32/v32tools/StubBios.v32      # là où vous avez décompressé l'archive zip
# ou ~/.local/lib/v32sim/bios/StubBios.v32 après make install
```

et donnez `-B /usr/local/Vircon32/Emulator/Bios/StandardBios.v32` pour les exécutions où vous voulez le vrai. Le chapitre 1 [décrit](01-introduction.fr.md#le-bios-et-les-deux-comptes-de-trames) ce qui les distingue.

> [!TIP]
> Quand une exécution se comporte autrement sur votre machine que dans un chapitre, vérifiez d'abord le BIOS : `-v` et `grep BIOS:` comme ci-dessus.

## Les outils qui construisent les cartouches

v32sim exécute des cartouches ; il faut autre chose pour les fabriquer. Les exemples de cette série sont construits avec **v32as** et le **`packrom`** officiel, à l'aide du script de compilation qu'écrit v32as : pour les premiers chapitres, il vous faut donc ces deux-là. La [série v32as](../v32as/02-installing.fr.md) les installe ; n'importe lequel des outils des autres séries ([v32cc](../v32cc/02-installing.fr.md), [v32lua](../v32lua/02-installing.fr.md), [v32cxx](../v32cxx/02-installing.fr.md)) peut remplacer v32as à partir du chapitre 7, où les exemples arrivent dans chaque langage.

Ce qui compte pour le débogage, c'est que la compilation demande des **fichiers de débogage** : `-g` pour v32as (et pour v32cc, v32lua et v32c++, qui le transmettent). Sans eux, v32sim exécute toujours tout, mais ne connaît aucun nom.

## Le mettre dans votre PATH

Un programme est trouvé quand son dossier est dans votre `PATH`. Les programmes installés avec `sysinstall` dans `/usr/local/bin` sont déjà trouvés ; pour une archive zip décompressée, ajoutez son dossier.

**Linux et macOS.** Ajoutez une ligne au fichier de démarrage de votre shell (`~/.bashrc` ou `~/.profile` pour bash, `~/.zshrc` pour zsh) et ouvrez un nouveau terminal :

```sh
export PATH="$PATH:/usr/local/Vircon32/DevTools:/usr/local/Vircon32/v32tools"
```

`make install` place le programme dans `~/bin`, que beaucoup de systèmes mettent déjà dans le `PATH` quand le dossier existe à la connexion ; si `v32sim` n'est pas trouvé après l'installation, ajoutez `$HOME/bin` de la même façon.

**Windows.** Ouvrez *Start*, cherchez *Edit the system environment variables*, choisissez *Environment Variables*, sélectionnez `Path` sous *User variables*, appuyez sur *Edit*, puis sur *New*, ajoutez `C:\Program Files\Vircon32\v32tools`, et ouvrez un **nouveau** terminal.

## Le manuel

v32sim a trois documents à lui, sur lesquels cette série s'appuie :

- `man v32sim` : chaque option, les variables d'environnement, les fichiers et les codes de sortie (en anglais ; en espagnol et en français avec `DEST_LANG`, ou sous les noms `v32sim.es.1` et `v32sim.fr.1` dans le dossier `docs/v32sim/` d'une archive zip). Depuis une archive zip, `man -l docs/v32sim/v32sim.1` la lit sans l'installer.
- `v32sim --help` : la liste des options, un écran par thème.
- **`help` à l'invite** : chaque commande, et `help COMMAND` pour l'une d'elles. Le chapitre [3](03-first-session.fr.md#obtenir-de-laide) le montre.

Le [README](https://github.com/wedge1020/v32sim/blob/main/README.md) et le [USAGE](https://github.com/wedge1020/v32sim/blob/main/docs/USAGE.md) du projet contiennent la même chose que la page de manuel, avec davantage d'exemples.

## Vérifiez votre installation

Lancez ces commandes dans un **nouveau** terminal.

1. **v32sim se lance.**

   ```sh
   $ v32sim --version
   v32sim 20261207-release
   ```

   Votre version peut être plus récente que celle que décrit cette série.

2. **Il trouve un BIOS, et le BIOS tourne.** Sans cartouche, le BIOS affiche son écran « pas de cartouche » et s'arrête ; `--console` affiche le texte resté à l'écran :

   ```sh
   $ v32sim -q -r -x --fast --max-frames=10 --console - </dev/null


     NO CARTRIDGE FOUND


     To play a game, please power off
     your console and insert a game
     cartridge compatible with Vircon32.
   $ echo $?
   0
   ```

   Le code de sortie 0 signifie que l'exécution s'est terminée sur le `hlt` du BIOS, comme il se doit. StandardBios affiche le même texte, après son logo.

3. **C'est le BIOS que vous attendez.**

   ```sh
   v32sim -v -q -r -x --fast --max-frames=10 - </dev/null 2>&1 | grep 'BIOS:'
   ```

   doit nommer `StubBios.v32` si vous avez défini `V32BIOS` comme [plus haut](#quel-bios), ou si aucun StandardBios n'est installé.

4. **L'invite fonctionne.** Tapez `v32sim -` et appuyez sur Entrée. Vous devriez voir une bannière, deux lignes décrivant la première instruction du BIOS, et une invite `v32sim>`. Tapez `help`, puis `quit`.

5. **Les outils de cartouche fonctionnent.** `v32as --version` et `command -v packrom` doivent tous deux répondre. Le chapitre 3 construit la première cartouche.

## Dépannage

| Symptôme | Cause et solution |
|---|---|
| `v32sim: command not found` | Son dossier n'est pas dans le `PATH`, ou le terminal a été ouvert avant que vous le modifiiez. Ouvrez un nouveau terminal ; vérifiez avec `echo $PATH`. |
| `error while loading shared libraries: libreadline.so.8` | La bibliothèque d'exécution readline manque. Installez `libreadline8` (Debian, Ubuntu), `readline` (Fedora) ou `brew install readline` (macOS). |
| `readline/readline.h: No such file or directory` à la compilation | Les fichiers de *développement* de readline manquent : `libreadline-dev`, `readline-devel` ou le `readline` de Homebrew. |
| `[ERROR] Could not open '/usr/local/Vircon32/Emulator/Bios/StandardBios.v32' for reading`, code de sortie 11 | Aucun BIOS n'a été trouvé nulle part : le StubBios n'est pas là où v32sim le cherche (un programme copié loin de son dossier `bios/`, par exemple). Gardez `StubBios.v32` à côté du programme, définissez `V32BIOS` ou donnez `-B FILE`. |
| La cartouche ne démarre qu'après environ 250 trames | v32sim a trouvé StandardBios. Ce n'est pas une erreur ; définissez `V32BIOS` sur le StubBios pour retrouver cette série ([Quel BIOS](#quel-bios)). |
| `[ERROR] Could not open 'FILE' for reading`, code de sortie 11 | Le nom de la cartouche (ou du fichier `-B`) est faux. Le code 21 signifie plutôt que le fichier existe mais n'est pas un `.v32`. |
| v32sim semble bloqué après `-r` | Il exécute la cartouche en temps réel, et une boucle de jeu ne finit jamais. Appuyez sur Ctrl-C pour obtenir une invite, ou ajoutez `--max-frames=N` ; le chapitre [3](03-first-session.fr.md#arrêter-un-programme-en-cours-dexécution) en dit plus. |
| Une compilation échoue avec un message sur `flex` ou `bison` après que vous avez modifié un fichier `.l` ou `.y` | Installez-les et lancez `make gen` ; sinon, ne touchez pas à ces fichiers et `make` utilise `gen/`. |
| Les objets semblent ne pas prendre en compte une option modifiée | Lancez `make clean` quand vous passez de `make` à `make debug` ou `make asan`, ou inversement. |

Si vous tombez sur un cas que ce tableau ne couvre pas, relancez la commande avec `-v` et ouvrez un ticket sur le [dépôt de v32sim](https://github.com/wedge1020/v32sim/issues) en y joignant la sortie.

---

← [1. Introduction](01-introduction.fr.md) · [Index](README.fr.md) · [3. Une première session](03-first-session.fr.md) →
