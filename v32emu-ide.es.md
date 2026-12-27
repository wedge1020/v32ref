[English](v32emu-ide.md) | **Español** | [Français](v32emu-ide.fr.md)

# Seguir los tutoriales en el IDE de v32emu

[v32emu](https://github.com/wedge1020/v32emu) es un emulador de Vircon32 para el escritorio y para el navegador web. Su versión web trae un **IDE**: un editor, las v32tools (v32cc, v32c++, v32csharp, V32BASIC, v32lua, v32as y v32opt), editores de imágenes, mapas de tiles, música y sonidos, y el emulador con el depurador de v32sim, todo en una sola página web. No hay que instalar nada, así que es el camino más corto para probar lo que enseñan estos tutoriales.

El IDE también puede mostrar los propios tutoriales. Se abren en un panel junto a tu programa, y los ejemplos se abren como proyectos que puedes ejecutar y cambiar.

## Contenido

- [Conseguir el IDE](#conseguir-el-ide)
- [Leer y ejecutar](#leer-y-ejecutar)
- [Compilar: los comandos y el botón](#compilar-los-comandos-y-el-botón)
- [Imágenes, mapas y sonidos](#imágenes-mapas-y-sonidos)
- [Depurar](#depurar)
- [Lo que se queda en la línea de comandos](#lo-que-se-queda-en-la-línea-de-comandos)
- [Para el profesorado](#para-el-profesorado)

## Conseguir el IDE

Hay tres formas, de menos a más trabajo:

- **En la web.** [wedge1020.github.io/v32ref](https://wedge1020.github.io/v32ref/) tiene una página para cada serie, solo con su lenguaje, con la serie abierta y su primer programa cargado. Tus proyectos se guardan en tu navegador, en tu ordenador; exporta lo que te importe. Un centro escolar o un club puede alojar las mismas páginas por su cuenta.
- **Desde una versión publicada.** El zip `v32emu-VERSION-web.zip` de las [versiones publicadas de v32emu](https://github.com/wedge1020/v32emu/releases) lo trae todo en una carpeta, estos tutoriales incluidos. Pon la carpeta en un servidor web, o sírvela en tu propio ordenador: `python3 -m http.server` en esa carpeta y luego abre `http://localhost:8000/ide.html`. El archivo `v32ide.html` que contiene es el IDE entero en una sola página, y se abre desde el disco con un doble clic.
- **Desde el código fuente.** `make web ide V32REF=../v32ref` en v32emu, como describe su [documento del IDE](https://github.com/wedge1020/v32emu/blob/main/docs/IDE.md).

> [!NOTE]
> Una página abierta desde el disco puede no leer los archivos que tiene al lado. Por eso, en `v32ide.html` los tutoriales vienen de GitHub, o de un archivo `.zip` que tú elijas: el panel lo pregunta. `make library-zip` en v32ref genera ese archivo, y el navegador lo conserva.

## Leer y ejecutar

1. Pulsa **Tutoriales**, arriba a la izquierda. El panel muestra la lista de series; la del lenguaje de tu proyecto está abierta.
2. Elige un capítulo. Sus ejemplos aparecen bajo el título, y cada enlace a un programa en el texto empieza con un ▶.
3. Haz clic en un ejemplo. Se convierte en un proyecto propio, con los archivos que necesita. Pulsa **Ejecutar** (Ctrl+Intro, en un Mac Cmd+Intro).
4. Cámbialo. El proyecto es tuyo; la copia del tutorial se queda como está. Cuando vuelvas a abrir el mismo ejemplo, el IDE te preguntará si quieres seguir con tu copia o empezar de nuevo.

Los listados tienen dos botones: **Copiar**, e **Insertar**, que pone el listado en tu programa donde está el cursor. **F1** en el editor busca la palabra que está en el cursor: una instrucción o un puerto de E/S en la [referencia del lenguaje ensamblador](asmref.es.md), o una función de las bibliotecas de Lua. El borde del panel se puede arrastrar, y el IDE recuerda la página y el lugar donde lo dejaste.

Algunos ejemplos existen para mostrar un mensaje de error. No compilan, y el IDE lo avisa al abrir uno.

## Compilar: los comandos y el botón

Los capítulos compilan con comandos, y vale la pena conocerlos. **Compilar** y **Ejecutar** hacen los mismos pasos. Esto es lo que hace un capítulo y lo que ocurre en el IDE:

| En los capítulos | En el IDE |
| --- | --- |
| `v32cc game.c -o obj/game.asm --rom-xml obj/game.xml`, `v32lua`, `v32c++`, `v32csharp`, `V32BASIC` | **Compilar**. El panel Salida muestra cada comando con sus opciones |
| `./Make.sh`: ensamblar, convertir las imágenes y los sonidos, `packrom` | también **Compilar** |
| `--hosted`, `--int`, `--alloc=gc`, `-Wextra` y otras opciones | **Opciones…**, una línea para cada herramienta |
| el gemelo optimizado, `gameOpt.v32` | **Opciones…**, *Optimizar con v32opt*, con el nivel |
| arrancar el emulador con `bin/game.v32` | **Ejecutar** |
| mirar `obj/game.asm` | no se muestra; compila en la línea de comandos para leerlo |
| el cartucho, `bin/game.v32` | **Bajar .v32** lo guarda como archivo |

Los mensajes de error son los de las propias herramientas. Aparecen en el panel Salida, donde un clic lleva a la línea. Las herramientas son los mismos programas, compilados para el navegador, y generan el mismo ensamblador y los mismos cartuchos.

`Make.sh`, `Make.bat` y los Makefiles no se ejecutan. El IDE solo lee de ellos unos pocos datos, como las carpetas indicadas con `-I`. Para llevarte un proyecto a la línea de comandos, usa **Exportar**; para traer uno de allí, **Importar** o **Abrir carpeta**.

## Imágenes, mapas y sonidos

Un clic en un archivo abre el editor que corresponde a su tipo:

- `.png`: el editor de texturas. También marca regiones y puntos de anclaje, y los escribe como constantes para tu lenguaje, así que no hay que contarlos a mano como en los capítulos de gráficos.
- `.tmx`: el editor de mapas de tiles. Abajo está la línea que incorpora la capa al programa: `#tilemap`, `--#tilemap`, `TILEMAP` o `%tilemap`. Los capítulos de datos de las series lo explican, por ejemplo [el de v32cc](v32cc/13-data-tilemaps-and-saves.es.md).
- `.tone`: el editor de música, para las canciones V32SYNTH de los capítulos de sonido.
- `.wav` y otros sonidos: el editor de sonido, que halla los números para los puntos de bucle.

El **+** que hay junto a la lista de archivos crea uno nuevo de cualquiera de estos tipos.

## Depurar

Un clic a la izquierda de un número de línea pone un punto de ruptura. Entonces **Ejecutar** se detiene allí y abre el depurador debajo de la imagen. Es el de v32sim: lo que la [serie de v32sim](v32sim/README.es.md) dice sobre `break`, `print`, `watch`, `step`, `backtrace` y los demás vale aquí, escrito en la línea del depurador. F9 detiene y continúa, F10 es `next`, Mayús+F10 `step`, Ctrl+F10 `finish`.

Las opciones de la línea de comandos de v32sim, como `--screenshot-at`, `--frame-stats` o la entrada mediante scripts, no tienen equivalente en el IDE. Para las pruebas que se ejecutan solas, instala v32sim.

## Lo que se queda en la línea de comandos

- La [serie de v32opt](v32opt/README.es.md) y la mayor parte de la serie de v32sim tratan de ejecutar tú esas herramientas. Sus páginas se pueden leer en el IDE; sus programas no se ofrecen como proyectos.
- Tampoco se ofrecen unos pocos ejemplos de las series de lenguajes: los que enseñan un Makefile o una biblioteca (`.v32a`), los que unen objetos a mano, los que construyen una BIOS o los que necesitan opciones como `-D`. El IDE ofrece 425 programas, y los demás están en las carpetas `examples/`.
- Los dispositivos de red de v32io no existen en un navegador. El teclado, el ratón, los discos y un terminal, sí.

## Para el profesorado

Una sola copia del IDE en un servidor web basta para muchas páginas. Una página tuya decide lo que ofrece: los lenguajes, un proyecto con el que empezar, archivos que no se pueden cambiar y el capítulo que está abierto. Esta es para una práctica sobre gráficos en C:

```html
<!DOCTYPE html>
<meta charset="utf-8">
<title>Lab 4</title>
<body style="margin:0">
<div data-v32ide data-languages="c" data-project="lab4" data-files="main.c,ship.png"
     data-library="/v32emu/library/" data-read="v32cc/07-graphics.md"></div>
<script src="/v32emu/ide.js"></script>
```

Las páginas propias de una asignatura también pueden estar en el panel, como archivos Markdown con sus propios ejemplos. El [documento del IDE](https://github.com/wedge1020/v32emu/blob/main/docs/IDE.md) de v32emu enumera todos los atributos y describe el archivo que necesita una biblioteca, `library.json`. En v32ref lo escribe `make library`.

Siguiente: elige una serie en la [presentación general](README.es.md#por-dónde-empezar)
