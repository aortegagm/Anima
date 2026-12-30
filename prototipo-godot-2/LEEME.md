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
