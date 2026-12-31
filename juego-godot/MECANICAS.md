# Mecánicas y pantallas del juego actual (para pasarlas a Godot)

Sacado del código del juego en el navegador (`js/`). Cada fila es una pieza que hay que rehacer en
Godot. «Estado» dice cómo va en `juego-godot/`.

Estados: ✅ hecho (se puede probar) · 🟡 empezado · ⬜ por hacer.

## Mundo

| Pieza | Qué hace hoy (archivo) | Estado |
|---|---|---|
| Pueblo en 3D (HD-2D) | Casas, árboles, faroles, cielo, luz del día (`world3d*.js`) | 🟡 Villa Musgo (pruebas 4–5) |
| Caminar con joystick | Movimiento libre con joystick táctil y teclado (`world.js`, `mobile.js`) | ✅ Villa Musgo jugable (prueba 6) |
| Hablar con la gente | Cuadro de diálogo, NPCs con rutinas (`world.js`, `npcai.js`) | ✅ Villa Musgo jugable (prueba 6) |
| Compañero que te sigue | Tu ánima camina detrás (`world.js`) | ✅ Villa Musgo jugable (prueba 6) |
| Pasto con ánimas salvajes | Encuentros al caminar por el pasto alto (`world.js`, `wildlife.js`) | ✅ Villa Musgo jugable (prueba 6) |
| Interiores de casas | Entrar por puertas (`interiors2.js`, `world3d_interior.js`) | ⬜ |
| Rutas, cuevas y gimnasios | Mapas de la región (`maps.js`, `world3d_caves.js`, `world3d_gyms.js`) | ⬜ |
| Reloj, día/noche y clima | Hora del juego, lluvia, faroles de noche (`clock.js`) | ⬜ |
| Habilidades de campo | Cortar, Romper, Nadar, Iluminar; zonas secretas; recolección (`world2.js`) | ⬜ |
| Puzzles | Rocas en placas, cristales encadenados (`puzzles.js`) | ⬜ |
| Sigilo y lanzar en el mapa | Agacharse, lanzar esferas y cebos sin entrar al combate (`wildlife.js`) | ⬜ |
| Grietas (mazmorras) | Pisos generados al azar con cofres y alfas (`dungeon.js`) | ⬜ |
| Mapa de la región y viaje rápido | Maqueta 3D de la región (`regionmap3d.js`, `ux.js`) | ⬜ |
| Eventos del calendario | Mercado del sábado, alfas del domingo (`events.js`) | ⬜ |
| Misiones | Encargos con «!» y «?» sobre la cabeza (`quests.js`) | ⬜ |
| Historia | Capítulo 1, capítulo 2 (Gran Eclipse), postjuego (`story.js`, `chapter2.js`) | ⬜ |

## Combate

| Pieza | Qué hace hoy (archivo) | Estado |
|---|---|---|
| Combate en tiempo real | Mueves a tu ánima en la arena, 4 ataques con recarga, esquiva (`battle.js`) | ✅ combate jugable (prueba 6) |
| Barra de ataques y PS | Paneles de vida, barra con nombre, potencia y recarga (`battle_hud.js`) | ✅ combate jugable (prueba 6) |
| Táctica del rival | Presiona, se reposiciona, castiga (`battleai.js`) | ✅ combate jugable (prueba 6) |
| Tipos y eficacia | 10 tipos con tabla de ventajas (`data.js`) | ✅ combate jugable (prueba 6) |
| Efectos de cada ataque | 69 ataques con su forma (`attackfx.js`, `battlefx3d.js`) | 🟡 21 formas en la galería (prueba 6) |
| Dúo y sinergia | Invocar a la segunda ánima unos segundos (`combat2.js`) | ⬜ |
| Ataques cargados y contraataque | Mantener para cargar; contraataque tras esquiva perfecta (`combat2.js`) | ⬜ |
| Terreno interactivo | El fuego quema la hierba, lo eléctrico electrifica el agua (`combat2.js`) | ⬜ |
| Selector táctico | Tiempo lento al 25 % para elegir ataque (`controls2.js`) | ⬜ |
| Captura | Controlas al entrenador y lanzas esferas en arco (`capture.js`) | 🟡 esfera desde el combate salvaje; falta el lanzamiento en arco controlado (prueba 6) |
| Combate en el mapa | Pelear en el mismo lugar del mapa, sin cambiar de escena (`fieldbattle.js`) | ⬜ |
| Entrenadores y jefes | Combates contra personas y líderes de gimnasio (`world.js`, `story.js`) | ⬜ |
| Experiencia, nivel y evolución | Subir de nivel, aprender ataques, evolucionar (`game.js`) | 🟡 EXP, niveles y evolución de los iniciales (en esta prueba al nivel 10); faltan ataques nuevos (prueba 6) |

## Ánimas

| Pieza | Qué hace hoy (archivo) | Estado |
|---|---|---|
| 120 especies | Datos, tipos y ataques que aprenden (`data.js`) | 🟡 80 de 120 con dibujos (los que tienen tiras de PixelLab) |
| Dibujos y animaciones | Reposo, caminar, correr, atacar, disparar, golpe, caer (`framesprites.js`) | ✅ 80 especies con tiras de PixelLab (prueba 6) |
| Constelación | Tablero de crecimiento con nodos y llaves (`board.js`, `board_ui.js`) | 🟡 tablero, Esencia y nodos; cuentan estadísticas, talentos y nodo clave; faltan PS, Velocidad y ataques nuevos (prueba 6) |
| Altar de Quimeras | Fusiones de dos ánimas (`chimeras.js`) | ⬜ |
| Códice | Libreta de campo con el ánima a tamaño real y su hábitat (`codice2.js`) | ⬜ |

## Menús y pantallas

| Pieza | Qué hace hoy (archivo) | Estado |
|---|---|---|
| Pantalla de título | Atardecer en 3D sobre el valle (`title3d.js`) | ⬜ |
| Menú de pausa | Equipo, mochila, códice, mapa, opciones (`polish.js`, `ui.js`) | 🟡 equipo y mochila (prueba 6) |
| Equipo | Lista de tus ánimas con PS y nivel (`ui.js`) | ✅ hasta 6, «Poner primero» (prueba 6) |
| Mochila | Bolsillos, objeto ampliado y descripción (`bag2.js`) | 🟡 pociones y esferas (prueba 6) |
| Equipamiento del entrenador | 6 ranuras, 6 rarezas (`gear.js`, `gear_ui.js`) | ⬜ |
| Tienda y PC | Comprar, guardar ánimas (`ui.js`) | ⬜ |
| Opciones | Volumen, calidad (`ui.js`) | ✅ calidad alta / media / baja (prueba 6) |
| Partidas guardadas | 3 ranuras y autoguardado (`ux.js`, `game.js`) | ⬜ |
| Modo práctica | Combates libres desde el título (`practice.js`) | ⬜ |
| Campo de entrenamiento | Lecciones guiadas (`ux.js`) | ⬜ |
| Controles táctiles y mando | Joystick y botones que cambian según la escena (`mobile.js`) | ✅ Villa Musgo jugable (prueba 6) |
| Música y sonidos | Chiptune sintetizado (`audio.js`) | 🟡 pistas de la prueba 5 |
