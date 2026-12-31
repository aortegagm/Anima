# Ánima en Godot (prueba 6)

Proyecto nuevo del juego en Godot 4.8 + Blender, a partir de la prueba 5 (60 FPS en el S25+).
Se va pasando el juego actual pieza por pieza; la lista completa está en `MECANICAS.md`.

## Qué hay

- **Villa Musgo jugable** (`godot/scripts/jugar.gd`, `controles.gd`): eliges Tofu, Buppa o Parker.
  Caminas con el pulgar izquierdo (o flechas/WASD). Botones A y B como en el juego en JavaScript:
  A (o E / Z / Enter) habla, B (o Mayús / X) corre mientras lo aprietas. En los diálogos, A, B o
  tocar la pantalla muestran el texto entero y luego pasan al siguiente. Tu ánima te sigue
  caminando (y corre si corres), el pasto alto tiene ánimas salvajes, el pozo te cura y Tomás te reta.
  - Combate real: mueves a tu ánima por la arena, 4 ataques con recarga (J K L I o 1-4),
    esquivar (espacio) con «esquiva perfecta» si es justo a tiempo. El rival se mueve, mantiene
    distancia y elige ataques. Tipos y eficacia, golpes críticos, victoria con EXP y celebración.
    Si pierdes, despiertas junto al pozo.
  - Atrapar: contra ánimas salvajes aparece «Atrapar» (o tecla C). Mientras más débil esté, más
    fácil. La atrapada entra a tu equipo (hasta 6).
  - Menú (botón arriba a la derecha o Esc), con el mismo diseño y letra del juego en JavaScript:
    Ánimas (vitrina y lista; al tocar una: Datos, Poner primero, Constelación), ficha con
    Datos / Ataques / Evolución, Mochila (cuero, bolsillos, «Usar» y en qué ánima), Constelación
    y Ficha de entrenador.
  - Constelación (`scripts/constelacion.gd`), con el diseño del juego en JavaScript: retrato,
    Esencia, Llaves y bonos a la izquierda; tablero con los íconos de cada nodo; detalle abajo con
    botón ACTIVAR (o tocar dos veces el nodo). En los nodos de ataque, una demostración pequeña del
    ataque (tu ánima contra un ánima de práctica) que se abre en grande al tocarla; al activarlo se
    aprende y, si ya sabe 4, eliges cuál olvidar. Estadísticas, talentos, nodo clave y ataques
    nuevos cuentan en el combate. Las estadísticas de cada especie (las del juego) cambian el daño.
  - Evolución: Tofu, Buppa y Parker evolucionan (Mistofa, Buclón, Gatumbra) con escena propia.
    En esta prueba al nivel 10 para verla pronto; en el juego es al 16. Video `video/evolucion.mp4`.
- **Galería de ataques** (`scripts/ataques.gd`): 21 ataques con formas distintas: bumerán de hojas,
  tornado de área, remolino que arrastra, rayo desde el cielo con marca de aviso, cadena eléctrica,
  lluvia de brasas sobre una zona, terremoto, meteoro con sombra que avisa, raíces que brotan,
  enjambre que persigue, bola de sombra, runa en el suelo, embestida, escudo y gran ola.
  Los ataques de zona avisan dónde caen y se pueden esquivar saliendo de la marca.
- **Desfile de ánimas**: las 80 especies que ya tienen animaciones de PixelLab, en Godot.
- **Calidad alta / media / baja** en la pantalla de inicio (baja: para celulares de gama media).

## Probar

```bash
cd juego-godot/godot
godot --path .                       # con ventana
SALTAR=jugar godot --path .          # directo a jugar (INICIAL=buppa para otra ánima)
SALTAR=jugar BOT=1 godot --path .    # juega solo (para grabar o revisar)
SALTAR=galeria godot --path .        # galería (SOLO="Tornado,Rayo" para ver algunos)
SALTAR=desfile godot --path .
sh exportar_web.sh                   # versión web en juego-godot/web
```

Videos en `video/`. Reglas de rendimiento: `prototipo-godot-5/LECCIONES.md`.
