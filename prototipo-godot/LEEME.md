# Prueba de Ánima en Godot 4 + Blender (pixel art)

Prueba de estilo pedida por Alejandro (30/12/2026): Villa Musgo y un combate hechos con las
mismas herramientas que Deep Wake, pero en pixel art. No es el juego: es una escena guionada
que se graba sola en video para decidir si conviene mudar Ánima a Godot.

Video: `video/anima_godot_prueba.mp4` (1080p, 1 min 23 s, con música y sonidos).

## Cómo está hecho

- **Arte (Blender 5.3, por código)** en `blender/`:
  - `kit.py`: escena, cámara ortográfica y el paso a pixel art. Cada dibujo se renderiza 4 veces
    (luz, color plano, pieza y profundidad) y se arma en numpy: sombreado en 4 bandas (sombra
    fría, luz cálida), borde de color y líneas interiores donde una pieza tapa a otra.
  - `gente.py`: personajes chibi (jugador, abuela, niño, chica, Tomás), 4 vistas y acciones
    (reposo, parpadeo, mirar, caminar, hablar, lanzar, animar).
  - `animas.py`: Ignito y Burbujo, 4 vistas y acciones (reposo, parpadeo, correr, atacar,
    disparar, golpe, caer, animar).
  - `props.py`: gimnasio, centro, tienda, casas, árboles, pinos y objetos.
  - `suelo.py`: el plano de Villa Musgo (el mismo de `js/maps.js`) y el suelo pintado, con las
    sombras reales de casas y árboles calculadas en Blender.
  - `sonido.py`: la música son las canciones de Ánima (`js/audio.js`: pueblo, entrenador y
    victoria) sintetizadas a WAV; también los efectos.
- **Juego (Godot 4.8, GDScript)** en `godot/`: 480 × 270 píxeles ampliados sin suavizado.
  `scripts/main.gd` arma el pueblo y lleva el guion; `actor.gd` (personajes y ánimas con
  parpadeo y gestos), `fx.gd` (fuego, burbujas, chorro, zarpazos, números), `ui.gd` (diálogos
  con la letra de Ánima, barras de vida, letreros), `ambiente.gd` (nubes y mariposas).

## Regenerar

```bash
python3 -m venv bpyenv && bpyenv/bin/pip install bpy==5.3.1 numpy pillow scipy
cd blender && ../bpyenv/bin/python gente.py && ../bpyenv/bin/python animas.py && ../bpyenv/bin/python props.py && ../bpyenv/bin/python suelo.py && ../bpyenv/bin/python sonido.py
```

```bash
cd godot && godot --headless --editor --quit --path .
```

```bash
xvfb-run -a godot --path godot --write-movie /tmp/mov/f.png --fixed-fps 30
```

```bash
ffmpeg -framerate 30 -i /tmp/mov/f%08d.png -i /tmp/mov/f.wav -vf "scale=1920:1080:flags=neighbor,format=yuv420p" -c:v libx264 -crf 16 -tune animation -c:a aac video.mp4
```
