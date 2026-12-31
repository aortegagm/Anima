# Informe de la noche (31 de diciembre) — Ánima en Godot, prueba 6

**Para probar en el celular:** página «Ánima prueba 6» → https://claude.ai/artifact/7ctXHQi9xVuUuFpE9qsJRq
(pon el celular de lado; arriba a la izquierda ves los FPS).

## Qué hay nuevo

1. **Villa Musgo se puede jugar.** Eliges Tofu, Buppa o Parker. Caminas con el pulgar izquierdo,
   tu ánima te sigue, hablas con la gente, el pozo cura, Tomás te reta y en el pasto alto salen
   ánimas salvajes.
2. **Combate real controlado por ti.** Mueves a tu ánima, 4 ataques con recarga, esquivar (con
   «esquiva perfecta»), tipos y eficacia, golpes críticos. El rival se mueve y elige ataques.
3. **Atrapar ánimas** con esferas (más fácil si está débil). Equipo de hasta 6.
4. **Menú** (botón arriba a la derecha): Equipo (con «Poner primero»), Mochila (pociones) y
   **Constelación** (el tablero de crecimiento del juego, con Esencia y nodos).
5. **Niveles, experiencia y evolución**: Tofu → Mistofa, Buppa → Buclón, Parker → Gatumbra.
   En esta prueba evolucionan al nivel 10 para verlo pronto (en el juego es al 16).
6. **21 ataques con formas distintas** (galería): bumerán, tornado, remolino que arrastra, rayo
   con marca de aviso, cadena eléctrica, lluvia de brasas, terremoto, meteoro con sombra de aviso,
   raíces, enjambre, bola de sombra, runa, embestida, escudo, gran ola y los 6 de antes.
   Los ataques de zona avisan dónde caen y se esquivan saliendo de la marca.
7. **Las 80 ánimas con animaciones** dentro de Godot (desfile).
8. **Calidad alta / media / baja** en la pantalla de inicio (baja: para celulares de gama media).
9. **Celebración arreglada**: los brazos ya no se separan del cuerpo (el protagonista se ve bien;
   la abuela y el niño quedaron aceptables, con detalles finos que se pueden pulir).

Videos (en `juego-godot/video/`): `villa_musgo_jugable.mp4`, `galeria_ataques.mp4`,
`desfile_animas.mp4`, `evolucion.mp4`.

## Una decisión que tomé

Pediste crear todas las ánimas en Blender. Al revisar, el juego ya tiene **80 especies con
animaciones completas de PixelLab** (reposo, caminar, correr, atacar, disparar, golpe y caer, de
frente, de lado y de espalda). Se ven mejor que lo que salía de Blender, así que las usé directo
en Godot. Blender queda para poses que falten (como la de celebrar). Las 40 especies que faltan
para llegar a 120 todavía no tienen dibujo.

## Qué se probó y qué no

- Probado: todo con un «jugador automático» que usa los mismos botones que tú (habla con Tomás,
  pelea, se cura, falla y acierta una esfera, pone primera a la nueva, evoluciona), sin errores.
  La página carga y deja jugar en un navegador de computadora.
- **No probado: en un celular real.** No sé todavía cómo van los FPS en el S25+ con todo lo nuevo,
  ni si los botones táctiles quedan cómodos. Es lo primero que conviene revisar.
- Lo que aún es parcial: en la Constelación ya cambian el combate Ataque, Especial, Defensa,
  los talentos (Fuerza, Ferocidad, Furia, Puntería, Celeridad, Contraataque, Piel Dura,
  Regeneración) y el nodo clave. PS, Velocidad, Vitalidad y los nodos de ataque nuevo se activan
  pero aún no hacen efecto (la pantalla lo avisa). Las puertas siguen cerradas (no hay interiores). Tofu, Buppa y Parker usan por ahora la
  forma del tablero de Psiqui, Guijín y Umbrín.

## Lo que sugiero después

1. Que lo pruebes en el celular y me digas FPS y cómo se sienten los controles.
2. Interiores (tu casa, el laboratorio) y el gimnasio de Hiedra.
3. Que PS, Velocidad y los ataques nuevos de la Constelación hagan efecto.
