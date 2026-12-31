# Lecciones aprendidas: rendimiento en el celular (prueba 5, Godot + Blender)

Meta que puso Alejandro: en su Galaxy S25+ (alta gama) el juego no debe bajar de 60 cuadros por
segundo (FPS), porque en celulares más modestos va a ir peor. Se llegó a la meta en 9 rondas
(5 a 5i), cada una medida por él en el celular.

## Cómo fue, ronda por ronda

| Versión | Qué se cambió | Resultado en el S25+ (calidad alta) |
|---|---|---|
| 5 | Primera versión web, calidad «baja» y «alta» | Baja se veía mal; alta, menos nítida que el video |
| 5b | Todo a 1920×1080 como el video; calidad «media» | 45–54 FPS, 12–13 tirones. Media no era más rápida |
| 5c | Faroles con luz pintada; sonidos cargados al inicio; filtro de cámara más liviano | 61–65 FPS, 12–14 tirones, todos en el combate |
| 5d | Luz de los ataques pintada; quitar dos líneas en pantalla; rutas que no atraviesan objetos | 60 FPS, 7–9 tirones tras «chorro» y «aparece» |
| 5e | Un reproductor por sonido | 64 FPS, 7 tirones, 16 ms después del sonido (o sea, no era el sonido) |
| 5f | Mantener vivos los programas de dibujo de cada tipo de material | Sin cambio: la hipótesis era falsa |
| 5g | **Laboratorio de tirones**: cada parte de los ataques por separado | Mostró la causa: crear piezas de dibujo nuevas en cada ataque |
| 5h | Depósito de piezas reutilizables; estela con figura fija | Tirones de 7–10 a 2 |
| 5i | Música preparada al inicio; el laboratorio hace el precalentado | **60 FPS, 0 % de cuadros lentos, 1 tirón (durante el título)** |

## Lecciones

### Sobre cómo trabajar

1. **Medir en el equipo real.** En el servidor (sin tarjeta de video) todo va lento parejo y los
   tirones no se ven. Las mediciones del navegador en el servidor (1–8 FPS) no sirven de nada.
   Solo el celular dice la verdad.
2. **El promedio engaña.** 60 FPS de promedio puede esconder 10 pausas de 150 ms que se notan
   mucho. Hay que medir también el peor 1 %, los cuadros lentos y contar los tirones (más de 70 ms).
3. **Cada tirón con su contexto.** Lo que más sirvió fue que el resumen dijera en qué parte
   (pueblo/combate), en qué segundo y cuántos milisegundos después de qué evento ocurrió. «16 ms
   después del sonido» descartó el sonido: era el cuadro siguiente, el primero del efecto.
4. **No adivinar dos veces; aislar.** La 5e y la 5f fueron hipótesis razonables que no sirvieron
   (dos rondas de Alejandro perdidas). El laboratorio de la 5g, que prueba cada pieza por separado
   y 3 veces, dio la respuesta en una sola corrida. Si una hipótesis falla, armar un experimento
   que separe las causas antes de probar otra.
5. **Distinguir «primera vez» de «cada vez».** Repetir cada prueba 3 veces separó lo que cuesta
   solo la primera vez (preparar algo: se arregla precalentando) de lo que cuesta siempre (se
   arregla cambiando cómo se hace).
6. **El calor del celular confunde.** Tras el laboratorio (1,5 min de esfuerzo) la corrida normal
   dio 47 FPS; en frío, 60. La pantalla final, casi negra, marcando 44 FPS fue la pista. Medir en
   frío y una corrida a la vez.
7. **Descartar regresiones con números.** Ante una baja, se contaron las llamadas de dibujo de la
   versión anterior y la nueva (`DIBUJOS=1`): eran iguales, así que la baja no venía del código.
8. **Comparar lo visual en igualdad de condiciones.** Dos grabaciones de versiones distintas no
   coinciden en el tiempo y llevan a conclusiones falsas. Para comparar la estela nueva con la vieja
   se dejó la vieja como opción (`CINTA_VIEJA=1`) y se grabó el mismo momento con las dos.
9. **Lo que una persona ve, también lo revisa.** Alejandro notó un NPC atravesando un farol y una
   columna. Se agregó `CHOQUES=1`, que recorre la escena y avisa si alguien atraviesa un objeto;
   encontró además al protagonista atravesando el letrero.

### Sobre Godot en el celular (renderizador Compatibility, versión web)

10. **Crear y borrar piezas de dibujo durante el juego da tirones** (60–170 ms cada vez en el
    S25+). Las partículas que reutilizaban su material iban bien; las estelas, brillos y anillos que
    se creaban en cada ataque, no. Solución: un depósito (`_sacar` / `_fin` en `efectos3d.gd`) donde
    cada pieza se crea una vez, se dibuja en el precalentado y después se reutiliza.
11. **Las luces reales son caras.** Cada luz puntual obliga a dibujar otra vez lo que toca. Una luz
    pintada (un brillo sumado sobre el suelo) se ve casi igual y no cuesta.
12. **Rehacer una figura en cada cuadro es caro.** La estela pasó de rehacerse cada cuadro
    (ImmediateMesh) a una tira fija que un programa de dibujo propio acomoda a los puntos.
13. **En los programas de dibujo, las listas de datos van en vec4.** Las listas de vec3 o de
    números sueltos se leyeron mal (la estela salió corrida); en vec4 se leen bien.
14. **Precalentar** todo lo que se dibuja por primera vez (efectos, textos), casi transparente,
    mientras se muestra el título.
15. **Audio en el navegador: un reproductor fijo por sonido y por pista de música**, que suena una
    vez en silencio al cargar. Cambiarle el sonido a un reproductor compartido lo vuelve a preparar.
16. **Exportar a la web**: el paquete del juego se renombra a `juego.wasm` (el servidor de páginas
    rechaza `.pck`); en el código se usan los recursos importados, no los png/wav originales; las
    partículas y carteles necesitan `billboard_keep_scale = true`.

## Herramientas que quedaron

- **Medidor** (siempre en la versión web): FPS en pantalla y resumen al final con promedio, peor
  1 %, cuadros lentos, tirones, FPS por parte y los 3 peores tirones con su contexto.
- **Laboratorio de tirones**: botón en la pantalla de inicio, o `SALTAR=laboratorio`.
- `PERFIL=1`: anota en la consola los cuadros lentos. `DIBUJOS=1`: llamadas de dibujo cada 4 s.
- `CHOQUES=1`: avisa si un personaje atraviesa un objeto. `CINTA_VIEJA=1`: estela anterior.

## Lo que falta saber

- Todo se comprobó en un celular de alta gama. En uno de gama media no se ha medido.
- El pueblo usa unas 790 llamadas de dibujo, bastante para un celular. Juntar casas, árboles y
  adornos en menos piezas daría margen para equipos más modestos.
- Queda un tirón de unos 100 ms durante el título inicial, mientras se precalientan los efectos.
