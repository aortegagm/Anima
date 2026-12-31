# Plan de la noche (31 de diciembre)

Alejandro autorizó trabajar solo toda la noche, tomar decisiones y descargar lo necesario.
Proyecto nuevo: `juego-godot/` (Godot 4.8 + Blender), base de la prueba 5. Rama: `claude/keen-mayer-o6r208`.
Cada pieza termina con: video (`juego-godot/video/`) y, si se toca, página para el celular.
Reglas de rendimiento: ver `prototipo-godot-5/LECCIONES.md` (nada de crear piezas de dibujo en pleno juego;
todo con depósito y precalentado; luces pintadas).

## Tareas, en orden

1. [x] Lista de mecánicas del juego actual → `MECANICAS.md`.
2. [x] Celebración: los brazos ya no se separan del cuerpo (`blender/poses.py`, `vox.py`).
3. [x] Galería de ataques: 21 ataques (6 de la prueba 5 + 15 nuevos), `scripts/ataques.gd`. Video
       `video/galeria_ataques.mp4`. Formas pedidas: (proyectil, rayo, remolino de área, onda en el suelo,
       lluvia desde el cielo, tajo, embestida, trampa, aura, cadena eléctrica, enjambre, muro, vórtice que
       atrae, bumerán, meteoro, raíces). Escena `SALTAR=galeria`, video y página.
4. [x] Ánimas: cambio de plan. El juego ya tiene 80 especies con animaciones completas de PixelLab
       (reposo, caminar, correr, atacar, disparar, golpe, caer; frente, lado y espalda). Se usan esas
       tiras directo en Godot (`arte/tiras/`, `Arte.tira`) en lugar de rehacerlas en Blender, que se
       veían peor. Blender queda para poses que falten. Escena `SALTAR=desfile`.
5. [x] Villa Musgo jugable: joystick, hablar, pasto con ánimas salvajes y combate real controlado por
       el jugador (mover, 4 ataques con recarga, esquivar), rival con táctica. Página para el celular.
6. [x] Opción de calidad «baja» para celulares de gama media.
7. [x] Menús: pausa con Equipo, Mochila y Constelación (jugables, no solo video).
9. [x] Extra: atrapar ánimas con esferas y equipo de hasta 6.
10. [x] Extra: Constelación (tablero de crecimiento) con Esencia y nodos.
11. [x] Extra: evolución de los iniciales con escena propia.
8. [x] Informe de la mañana: `INFORME.md`.

Probado: galería, desfile y modo jugable sin pantalla (sin errores de script); modo jugable completo
con un jugador automático (`BOT=1`: habla con Tomás, combate, pasto alto, combate salvaje, pozo);
versión web en Chromium (pantalla de modos y entrar a jugar). No probado: en un celular real.

Avisos programados para retomar: 06:55, 09:30 y 12:00 UTC.
