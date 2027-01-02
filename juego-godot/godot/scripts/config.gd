class_name Config
## Ajustes elegidos en la pantalla de inicio (versión web para celular).

static var calidad := "alta"      # "alta" (como el video) o "media"
## Prueba de estilo «pintado» (árboles, pasto y suelo con pinceladas, luz cálida), solo en estos mapas.
## En la pantalla de título se cambia entre «pintado» y «pixel» para comparar.
static var estilo := "pintado"
const MAPAS_PINTADOS := ["pueblo_alba", "ruta1", "villa_musgo"]
static func pintado() -> bool:
	return estilo == "pintado" and mapa in MAPAS_PINTADOS
static var iniciado := false     # ya se pasó por la pantalla de inicio
static var laboratorio := false
static var inicial := "tofu"     # ánima inicial en la parte jugable
static var mapa := "villa_musgo"
## nombres de los mapas de la prueba 6 -> los del juego completo
const MAPA_VIEJO := {"villa": "villa_musgo", "gimnasio": "gym1"}       # mapa de la parte jugable (datos/<mapa>.json)
static var recorrido := false    # recorrido de prueba automático (mide los FPS de cada parte)
static var recorrido_paso := 0
static var recorrido_env := false   # RECORRIDO=1 (prueba desde la consola) ya se aplicó
static var grieta := {}          # la Grieta Ánima en la que estás: {tema, piso, semilla, nivel, ret: [mapa, x, y], L}
static var llegada = null        # [x, y, vista] donde aparece el jugador al cambiar de mapa
static var continuar := false
static var aviso := ""           # mensaje para mostrar al llegar a un mapa    # cargar la partida guardada en vez de empezar una nueva
static var modo := "video"       # video, galeria, desfile, jugar  # en vez del video, prueba cada parte de los ataques por separado

static func es_web() -> bool:
	return OS.has_feature("web")

## Aplica la calidad al renderizado.
static func aplicar(vp: Viewport, sol: DirectionalLight3D, post: ShaderMaterial) -> void:
	var alta := calidad == "alta"
	var baja := calidad == "baja"
	# Todo se dibuja a 1920x1080, como el video, y se ajusta a la pantalla (antes, en el celular, se
	# dibujaba a la resolución reducida que el navegador da a la página, y se veía borroso).
	# Baja (prueba 6): para celulares de gama media; el 3D a 60 % y sombras simples.
	if es_web():
		RenderingServer.directional_shadow_atlas_set_size(4096 if alta else (1024 if baja else 2048), true)
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if alta else (RenderingServer.SHADOW_QUALITY_HARD if baja else RenderingServer.SHADOW_QUALITY_SOFT_LOW))
	vp.msaa_3d = Viewport.MSAA_2X if alta else Viewport.MSAA_DISABLED
	vp.scaling_3d_scale = 1.0 if alta else (0.6 if baja else 0.8)
	if sol:
		sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if baja else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if post:
		post.set_shader_parameter("lite", baja)
