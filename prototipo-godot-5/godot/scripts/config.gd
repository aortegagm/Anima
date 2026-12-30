class_name Config
## Ajustes elegidos en la pantalla de inicio (versión web para celular).

static var calidad := "alta"      # "alta" o "baja"
static var iniciado := false     # ya se pasó por la pantalla de inicio

static func es_web() -> bool:
	return OS.has_feature("web")

## Aplica la calidad al renderizado.
static func aplicar(vp: Viewport, sol: DirectionalLight3D, post: ShaderMaterial) -> void:
	var alta := calidad == "alta"
	if es_web() or not alta:
		RenderingServer.directional_shadow_atlas_set_size(4096 if alta else 2048, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if alta else RenderingServer.SHADOW_QUALITY_HARD)
	vp.msaa_3d = Viewport.MSAA_2X if alta else Viewport.MSAA_DISABLED
	vp.scaling_3d_scale = 1.0 if alta else 0.7
	if sol:
		sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if alta else DirectionalLight3D.SHADOW_ORTHOGONAL
	if post:
		post.set_shader_parameter("lite", not alta)
