# Prueba de estilo 5: ataques nuevos en 3D, más ritmo y versión para celular (Godot 4 + Blender)

Quinta prueba. Base: la prueba 4 (pueblo en 3D real al estilo HD-2D).
Video: `video/anima_godot_prueba5.mp4` (1080p, con música y sonidos).

## Qué cambió respecto de la prueba 4

- **Más velocidad**: toda la escena corre un 20 % más rápido (`VEL = 1.2` en `main.gd`) y el
  combate tiene menos esperas entre golpes.
- **Ataques hechos de nuevo, dentro del mundo 3D** (`godot/scripts/efectos3d.gd`), con partículas
  que brillan, luz real que ilumina el suelo y a los personajes, humo, gotas con gravedad y ondas en
  el suelo. Texturas de los efectos: `fx_textures()` en `blender/texturas.py`.
  - Ascua: carga en la boca, bola de fuego con estela de llamas, chispas y humo, y explosión.
    Si falla, revienta en el suelo.
  - Burbuja: pompas que se bambolean y revientan en gotas.
  - Chorro: rayo de agua que corre, con espuma, rocío y salpicón (o charco si falla).
  - Zarpazo: tres tajos de luz que barren al rival, chispas y golpe seco.
  - Colmillo ígneo: dos mandíbulas de fuego que se cierran y una gran explosión.
  - Aura ígnea: anillo de fuego en el suelo, llamas que suben y luz que late.
  - Además: polvo al esquivar y correr, destello al salir de la esfera, brasas en la cola de Ignito.
- **Golpe con peso**: el juego se congela una fracción de segundo en cada impacto (`hitstop`) y la
  cámara da un tirón en el crítico (`kick`).
- **Versión web para medir el celular**: pantalla de inicio con «Calidad alta» y «Calidad baja»,
  FPS en la esquina y un resumen al final (promedio, peores momentos y cuadros lentos).
  Versión 5b, tras la primera prueba en un Galaxy S25+ (alta: 63 FPS de promedio, con algunos
  tirones; se veía más borroso que el video): ahora todo se dibuja a 1920×1080 y se ajusta a la
  pantalla, igual que el video. «Calidad media» reemplaza a la baja: conserva el filtro de cámara y
  solo baja un poco la nitidez del 3D y las sombras. Al empezar se dibuja una vez cada efecto, casi
  transparente, para que el celular no se trabe la primera vez que aparece. El resumen ahora también
  cuenta los tirones.
  Versión 5c, tras la segunda medición (alta 45–54 FPS, media 43–48, 12–15 tirones por vuelta;
  que la media no rindiera más mostró que el costo no estaba en la nitidez del 3D):
  - Los 8 faroles ya no son luces reales (cada una obligaba a pintar de nuevo todo el suelo): la
    luz va pintada, con halo y una mancha cálida en el suelo.
  - Los 16 sonidos se cargan al empezar (antes, cada sonido nuevo daba un tirón: 13 sonidos
    distintos para 12–15 tirones).
  - El filtro de cámara lee la imagen 12 veces por píxel en vez de 22, con el mismo aspecto.
  - El resumen muestra los FPS del pueblo y del combate por separado, y los 3 peores tirones con
    el segundo y lo que acababa de pasar.
  Versión 5d, tras la tercera medición (61–65 FPS de promedio, pero 12–14 tirones, todos en el
  combate justo al empezar un ataque, y dos líneas tenues en la pantalla):
  - La luz de los ataques va pintada (`LuzFalsa` en `efectos3d.gd`): cada luz real nueva hacía que el
    celular recalculara cómo dibujar el suelo y las casas.
  - Se quitaron las dos líneas: las causaba el filtro de cámara aligerado en la 5c (el borde entre
    la zona nítida y la desenfocada quedaba con un brillo apenas distinto).
  - Rutas corregidas: Leo ya no atraviesa el farol ni la columna del gimnasio, y el protagonista
    rodea el letrero de la entrada. `CHOQUES=1` recorre la escena y avisa si alguien atraviesa un
    objeto (faroles, árboles, casas, columnas, arbustos).
  Versión 5e, tras la cuarta medición (60 FPS de promedio, 7–9 tirones, casi todos justo tras los
  sonidos más largos: «chorro» y «aparece»):
  - Cada sonido tiene su propio reproductor, que suena una vez en silencio al cargar. Antes eran 8
    reproductores compartidos a los que se les cambiaba el sonido; en el navegador eso vuelve a
    preparar el audio cada vez.
  - El resumen dice cuántos milisegundos después del sonido llegó cada tirón, y `PERFIL=1` anota en
    la consola los cuadros lentos.
  Versión 5f, tras la quinta medición (64 FPS de promedio, 7 tirones, que llegaban 16 ms después del
  sonido «chorro», o sea en el primer cuadro del efecto y no por el sonido):
  - Godot borra el programa de dibujo de un tipo de material cuando no queda ningún material de ese
    tipo, y lo vuelve a armar en el siguiente uso (100–150 ms en el celular). `Efectos3D.vivo()`
    guarda una copia de cada tipo para siempre, así solo se arma una vez, en el precalentado.
  Resultado de la 5f: no cambió nada (los tirones siguen 16 ms después de «chorro», 140–150 ms).
  Esa explicación estaba equivocada; el código queda porque no estorba.
  Versión 5g: «Laboratorio de tirones» en la pantalla de inicio (o `SALTAR=laboratorio`). Lanza cada
  parte por separado, 3 veces cada una: el sonido, la pose, el chorro entero y cada pieza del chorro
  (estela, gotas, brillos, luz, nada visible), la cámara lenta, el destello, el texto, el golpe,
  zarpazo, ascua y polvo. Muestra en pantalla el cuadro más lento tras cada una. Sin tarjeta de video
  aquí no se nota ningún tirón (todo da 7 ms en la versión sin pantalla), así que el tirón viene del
  dibujo en el celular y no de la lógica del juego.
  Resultado del laboratorio en el S25+ (cuadro más lento, 3 veces): sin tirón el sonido, la pose,
  las gotas, la luz, el chorro «sin nada visible», la cámara lenta, el destello, el golpe y el
  polvo (15–36 ms). Con tirón: chorro completo 170/106/63, solo la estela 59–65, solo los brillos
  64–103, chorro al suelo 111–127, zarpazo 86–113, ascua 76–102, y el texto «¡Esquiva perfecta!»
  solo la primera vez (187). Lo común: crear piezas de dibujo nuevas (estelas, brillos, anillos);
  las partículas, que ya reutilizaban su material, iban bien.
  Versión 5h:
  - Depósito de piezas (`_sacar`/`_fin` en `efectos3d.gd`): brillos, anillos del suelo, luces
    pintadas y estelas se crean y dibujan una vez en el precalentado y después se reutilizan.
  - La estela ya no rehace su figura en cada cuadro: es una tira fija de 24 columnas que un programa
    de dibujo propio acomoda a los puntos (`CINTA_SH`). Los datos van en listas de vec4. Con
    `CINTA_VIEJA=1` se usa la estela anterior; grabadas igual, se ven idénticas.
  - Los textos de combate se dibujan una vez fuera de la pantalla al cargar.
  Resultado de la 5h en el S25+: en el laboratorio, la 2.ª y 3.ª vez de cada prueba ya dan 15–27 ms
  (antes 60–170). Solo quedaban picos la 1.ª vez porque el laboratorio se saltaba el precalentado.
  La corrida normal bajó de 7–10 tirones a 2, pero promedió 47 FPS. Con `DIBUJOS=1` la 5g y la 5h
  dibujan lo mismo (~790 llamadas de dibujo en el pueblo), así que esa baja no viene del código;
  lo más probable es calor tras el laboratorio (la pantalla final, casi negra, marcaba 44 FPS).
  Versión 5i:
  - El laboratorio hace el precalentado, como la escena normal.
  - Cada pista de música tiene su propio reproductor, preparado al cargar. El último tirón
    (83 ms a los 69 s) coincidía con el comienzo de la música de victoria.
  Resultado de la 5i en el S25+, en frío, calidad alta: promedio 60 FPS (pueblo 61, combate 59),
  0 % de cuadros bajo 30 FPS y 1 solo tirón (99 ms a los 3 s, durante el título inicial, mientras se
  precalientan los efectos). En el laboratorio ninguna prueba marca tirón. Meta cumplida en ese equipo.
  Pendiente posible para equipos más modestos: ~790 llamadas de dibujo en el pueblo; juntar casas,
  árboles y adornos en menos piezas daría más margen.
  Para exportarla: `godot/exportar_web.sh` (necesita las plantillas web de Godot 4.8).
- Atajos para revisar: `SALTAR=combate` empieza en el combate; `MEDIR=1` muestra el medidor en la
  computadora e imprime el resumen al salir.

---

# Prueba de estilo 4: mundo en 3D real al estilo HD-2D (Godot 4 + Blender)

Cuarta prueba. Base: la prueba 3 (combate en tiempo real, ánimas a 3/4, filtro HD-2D).
Video: `video/anima_godot_prueba4.mp4` (1080p, con música y sonidos).

## Qué cambió respecto de la prueba 3

- **El pueblo ahora es 3D de verdad** (`godot/scripts/mundo3d.gd`), como Octopath Traveler:
  casas con volumen (muros, techos a dos aguas con alero, puertas, ventanas con flores, toldos,
  chimeneas, barriles, pórtico con columnas en el gimnasio), cámara con perspectiva, sol de tarde
  con sombras reales que proyectan casas, árboles, faroles y personajes, luz ambiente azulada en la
  sombra y faroles con luz cálida.
- **Profundidad**: bosque en capas que sube por una colina detrás del pueblo, montañas y cielo al
  fondo con bruma, y una toma inicial que mira al horizonte y baja hasta el pueblo.
- **Texturas en pixel art** pintadas por código (`blender/texturas.py`, 32 píxeles por casilla, como
  los personajes): yeso, tablas, tejas con musgo, piedra, puertas, ventanas, toldos, pasto y el
  panorama del fondo. El suelo del pueblo es el mismo dibujo de la prueba 3, sin sombras pintadas.
- **Personajes, ánimas, árboles y faroles** siguen siendo los dibujos de PixelLab y de Blender,
  parados dentro del mundo 3D (`godot/shaders/sprite3d.gdshader`: píxel nítido y parejo, sombra
  con su silueta).
- **Ataques y textos** se dibujan encima en 2D, alineados con la cámara 3D (`Mundo3D.overlay()`).
- Atajo para revisar: `SALTAR=combate godot --path godot` empieza directo en el combate.

---

# Prueba de estilo 3: aspecto HD-2D y combate en tiempo real (Godot 4 + Blender)

Tercera prueba. Base: la prueba 2 (personajes de PixelLab, pueblo de Blender, ataques por código).
Video: `video/anima_godot_prueba3.mp4` (1080p, 1 min 26 s, con música y sonidos).

## Qué cambió respecto de la prueba 2

- **Aspecto tipo Octopath Traveler (HD-2D)**: el juego se dibuja en 1080p con el pixel art ×4 y
  un filtro de pantalla (`godot/shaders/hd2d.gdshader`) con los valores del juego original
  (`js/world3d.js`): desenfoque tipo maqueta (más arriba que abajo), brillo en lo claro, curva
  ACES, sombras frías y luces cálidas, bruma a lo lejos, rayos de sol suaves y viñeta. Se ajustó
  a colores algo más apagados y cálidos, más cerca de Octopath. Halos en faroles y puertas y
  motas de luz flotando (`godot/scripts/luces.gd`).
- **Combate en tiempo real** (`godot/scripts/combate.gd`): las ánimas se mueven libres dentro del
  anillo (se rodean, buscan su distancia), los disparos persiguen al rival, hay esquivas (una
  esquiva perfecta en cámara lenta), empujones al recibir golpes y una barra de ataques con recarga
  abajo, como en el juego. El guion elige qué ataque sale y cuándo; el movimiento es simulado.
- **Ánimas a 3/4 de tamaño**: con la cámara ×4 cada píxel del dibujo mide 3×3 en pantalla (los de
  las personas, 4×4), así se achican sin deformarse.

## Grabación a 1080p

```
xvfb-run -a -s "-screen 0 1920x1080x24" godot --path godot --write-movie v.avi --fixed-fps 30
ffmpeg -i v.avi -c:v libx264 -crf 21 -preset slow -pix_fmt yuv420p -c:a aac video.mp4
```

---

# Prueba de estilo 2: Villa Musgo y un combate (Godot 4 + Blender)

Segunda prueba, más pulida, para decidir si conviene mudar Ánima a Godot. Es una escena
guionada que se graba sola en video, no el juego.
Video: `video/anima_godot_prueba2.mp4` (1080p, 1 min 23 s, con música y sonidos).
La prueba 1 está en `../prototipo-godot/`.

## Qué cambió respecto de la prueba 1

- **Personajes y ánimas: los dibujos de PixelLab de Ánima, tal cual.** Se usan todas sus
  animaciones (caminar, correr, respirar, parpadear, lanzar, atacar, disparar, golpe, caer).
- **Poses que PixelLab no tenía** (hablar y celebrar) se hicieron en Blender con un modelo de
  cubitos armado desde los propios dibujos de frente, lado y espalda (`blender/vox.py`,
  `blender/poses.py`). Quieto, ese modelo reproduce el dibujo original píxel por píxel; luego se
  mueven la cabeza y los brazos. De lado solo se mueve la cabeza (los brazos se deformaban).
  Tomás (manos en los bolsillos) y la chica (pelo sobre los brazos) celebran saltando.
- **Ataques rehechos desde cero, sin PixelLab** (`godot/scripts/atk.gd`), dibujados por código
  con borde oscuro y 4–5 tonos: zarpazo, burbuja, ascua, chorro, colmillo ígneo y aura.
- **Pueblo con más detalle**: borde casi negro como los personajes, texturas (tablas, piedra,
  ladrillo, toldos a rayas), barriles, cajas, farolitos, puertas y paredes más altas para que
  estén en proporción con los personajes, y luz sin manchas (solo sol, sombras definidas).

## Regenerar

```
python3 blender/pl_export.py                      # copia los dibujos de PixelLab
/opt/tools/bpyenv/bin/python blender/poses.py     # poses nuevas (Blender)
/opt/tools/bpyenv/bin/python blender/props.py     # edificios y objetos (Blender)
/opt/tools/bpyenv/bin/python blender/suelo.py     # suelo y mapa
/opt/tools/bpyenv/bin/python blender/sonido.py    # música y efectos
cd godot && godot --headless --editor --quit --path .
xvfb-run -a godot --path godot --write-movie /tmp/mov/f.png --fixed-fps 30
ffmpeg -framerate 30 -i /tmp/mov/f%08d.png -i /tmp/mov/f.wav -vf "scale=1920:1080:flags=neighbor,format=yuv420p" -c:v libx264 -crf 16 -tune animation -c:a aac video.mp4
```

`pl_export.py` y `vox.py` leen los dibujos de `assets/` de Ánima (ruta al inicio de cada archivo).
Herramientas: Godot 4.8 y Blender 5.3 como módulo de Python (`bpy`).
