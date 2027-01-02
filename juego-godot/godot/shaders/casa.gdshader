// Paredes, techos y adornos de las casas: igual que un material normal con textura de pixel art, pero
// con el círculo para ver a través cuando la casa te tapa (ver_jug.gdshaderinc).
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/ver_jug.gdshaderinc"

uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform bool usa_tex = true;
uniform vec4 color : source_color = vec4(1.0);
uniform bool cut = false;
uniform float emit = 0.0;

void fragment() {
	if (tapa_jug(VERTEX, FRAGCOORD.xy, VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE)) discard;
	vec4 c = usa_tex ? texture(tex, UV) * color : color;
	ALBEDO = c.rgb;
	if (cut) {
		ALPHA = c.a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	EMISSION = c.rgb * emit;
}
