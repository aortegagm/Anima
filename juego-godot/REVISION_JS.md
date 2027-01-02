# Revisión: qué tenía el juego original y qué tiene la versión Godot

Revisé el README del juego original (que describe todo lo que hicimos), `docs/estilo.md`, los
documentos de `juego-godot/` y el código de los dos juegos (`js/` y `juego-godot/godot/scripts/`).
Este documento reemplaza la tabla vieja de `MECANICAS.md`, que estaba desactualizada.

Estados: ✅ ya está en Godot · 🟡 está, pero más simple que en el original · ⬜ falta.

## Decisiones que ya habíamos tomado (se mantienen)

- Estilo HD-2D (como Octopath): personajes y objetos en pixel art dentro de escenarios 3D con luz
  suave, profundidad y desenfoque. **El estilo pintado se descartó** (enero 2027).
- Pixel art nítido y sin titileo. Nada de figuras básicas de un solo color a la vista.
- Combate en el propio mapa, en tiempo real, con arena rectangular y ánimas dibujadas con PixelLab.
- Los iniciales se ven un poco más chicos que el resto; las alfas, más grandes.
- Todo se mide en el celular (S25+): cada efecto que pese se simplifica o queda solo en calidad alta.
- Alejandro prueba en el celular; se le habla en español simple.

## Mundo

| Pieza del original | Estado en Godot |
|---|---|
| **Si una casa o un árbol te tapa, se vuelve transparente** | ✅ agregado ahora: círculo transparente alrededor de tu personaje en casas y árboles |
| Caminar, hablar, tu ánima te sigue | ✅ |
| 51 mapas: pueblos, rutas, cuevas, interiores, gimnasios | ✅ |
| Entrenadores que te ven y te retan | ✅ |
| Pasto alto con ánimas salvajes | ✅ |
| Día y noche, faroles y ventanas encendidas, clima (lluvia, niebla) | ✅ |
| Luciérnagas de noche | ✅ |
| Sombras de nubes, mariposas | ✅ |
| Habitantes con rutinas según la hora (riegan, barren, vuelven a casa de noche) | ✅ |
| Hablar con tu compañero (tu ánima) | ✅ |
| Ánimas salvajes visibles que deambulan, persiguen o huyen; manadas; emboscadas desde la hierba | ✅ (ánimas bravas y tímidas, manadas, alfas y emboscadas de noche) |
| Sigilo (agacharse para que no te detecten) | ✅ |
| Lanzar esferas y cebos en el mapa; captura por sorpresa | ✅ |
| Habilidades de campo: Cortar, Romper, Nadar, Iluminar y zonas secretas | 🟡 Iluminar cuevas y obstáculos de la historia; revisar Cortar/Romper/Nadar |
| Recolección (bayas, minerales, hongos) y Taller | ✅ |
| Encargos de vecinos y tablón | ✅ |
| Mapa de la región y viaje rápido | ✅ (maqueta 3D con relieve, pueblos, caminos y niebla) |
| Calendario: mercado del sábado (20 % de descuento), doble de alfas el domingo, festival de farolillos | 🟡 el reloj sabe el día; faltan el mercado y el festival |
| Puzzles (Cámara del Eco, Santuario de Cristal, sellos de las grietas) | ⬜ |
| Grietas Ánima (mazmorras) | ✅ |
| Identidad de cada ciudad (barcas, lava, molinos, setas, vagonetas, cristales) | 🟡 revisar ciudad por ciudad |
| Interiores con cuadros, chimenea y haces de luz | 🟡 revisar |
| Plantas en maceta (12 especies) | 🟡 revisar |
| Pasos que suenan distinto según el suelo | ✅ |
| Música con variantes de noche, lluvia y eclipse | ⬜ |
| Transición con barrido de rombos al cambiar de lugar | ✅ |

## Combate

| Pieza del original | Estado en Godot |
|---|---|
| Combate en tiempo real, 4 ataques con recarga, tipos y eficacia | ✅ |
| Esquiva y esquiva perfecta | ✅ |
| Contraataque tras esquiva perfecta (×1,5) | ✅ |
| **Ataques cargados** (mantener para cargar hasta ×1,6) | ✅ |
| **Selector táctico** (tiempo al 25 % para elegir ataque) | ⬜ |
| **Dúo** (invocar a tu segunda ánima unos segundos, con la Sinergia) | ✅ |
| **Arte Ánima** (ataque definitivo con la Sinergia llena) | ✅ |
| **Terreno vivo**: el fuego quema la hierba, lo eléctrico electrifica el agua, los golpes rompen rocas | 🟡 hierba quemada y agua electrificada; faltan las rocas que se rompen |
| Árboles, rocas y casas bloquean el paso y los disparos (cubrirse) | 🟡 bloquean el paso; revisar los disparos |
| **Jefes con furia** a mitad de vida (líderes, legendarios, alfas) | ✅ |
| Líderes que se curan con Hiperpociones | ✅ |
| Alfas: más grandes, aura roja, botín, +10 % si las capturas | 🟡 tamaño y botín; revisar aura y el +10 % |
| Huir (puede fallar) | ✅ |
| Captura: controlas al entrenador y lanzas la esfera en arco, apuntando | ✅ modo captura: mueves al entrenador, apuntas y lanzas en arco |
| Esferas especiales (Pesada, Rápida, Nocturna, Red) | ✅ |
| Tu estilo cuenta (Puño Ardiente, Ojo de Halcón, Equilibrista) | ⬜ |
| Ánimas brillantes (colores raros) | ⬜ |
| Experiencia, niveles, evolución | ✅ |
| Evolución ramificada (estilo, hora, objeto, estadísticas, vínculo, lugar) | 🟡 revisar los caminos dobles |
| Amuletos | ✅ |
| Constelación | ✅ |
| Equipamiento del entrenador (6 ranuras, 6 rarezas) | ✅ |
| Fusiones (Altar de Quimeras) | ✅ |

## Pantallas y comodidades

| Pieza del original | Estado en Godot |
|---|---|
| Pantalla de título | ✅ (diseño nuevo) |
| Menú de pausa, equipo, mochila, códice, tienda, PC | ✅ |
| Guardado | 🟡 una partida con guardado automático; el original tenía 3 ranuras |
| Pausa y guardado al cambiar de app | ⬜ |
| Vibración al recibir golpes y al capturar | ⬜ |
| Mandos (Xbox, PlayStation, Backbone…) | ⬜ |
| Modo práctica desde el título | ⬜ |
| Campo de entrenamiento (Instructora Vega) | 🟡 revisar |
| Opciones (volumen, duración del día, vibración) | 🟡 solo calidad |

## Orden propuesto para traer lo que falta

1. **Mundo que se siente vivo:** luciérnagas, rutinas de los habitantes, hablar con tu compañero,
   pasos con sonido, transición de rombos.
2. **Combate completo:** ataques cargados, contraataque, Dúo y Arte Ánima con la Sinergia, furia de
   jefes, Hiperpociones de líderes, huir, terreno vivo.
3. **Captura como en el original:** apuntar y lanzar en arco; sigilo, cebos y captura por sorpresa;
   salvajes visibles que deambulan, manadas y emboscadas.
4. **Resto:** puzzles, calendario (mercado y festival), música de noche y lluvia, brillantes, estilo
   del jugador, 3 ranuras, pausa al cambiar de app, vibración, mando, modo práctica.
