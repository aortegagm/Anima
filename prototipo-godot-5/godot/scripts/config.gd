class_name Config
## Ajustes elegidos en la pantalla de inicio (versión web para celular).

static var calidad := "alta"      # "alta" (como el video) o "media"
static var iniciado := false     # ya se pasó por la pantalla de inicio
static var laboratorio := false  # en vez del video, prueba cada parte de los ataques por separado

static func es_web() -> bool:
	return OS.has_feature("web")

## Aplica la calidad al renderizado.
static func aplicar(vp: Viewport, sol: DirectionalLight3D, post: ShaderMaterial) -> void:
	var alta := calidad == "alta"
	# Todo se dibuja a 1920x1080, como el video, y se ajusta a la pantalla (antes, en el celular, se
	# dibujaba a la resolución reducida que el navegador da a la página, y se veía borroso).
	if es_web():
		RenderingServer.directional_shadow_atlas_set_size(4096 if alta else 2048, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if alta else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	vp.msaa_3d = Viewport.MSAA_2X if alta else Viewport.MSAA_DISABLED
	vp.scaling_3d_scale = 1.0 if alta else 0.8
	if sol:
		sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if post:
		post.set_shader_parameter("lite", false)
