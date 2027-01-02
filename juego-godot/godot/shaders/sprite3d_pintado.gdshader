// Estilo pintado (prueba): como sprite3d_lote.gdshader, pero los dibujos son pinturas de alta resolución
// (arte/pintado): se leen suaves y con mipmaps, no como pixel art. Con «viento», la parte de arriba
// se mece (pasto y matas); cada copia con su propio ritmo.
shader_type spatial;
// shadows_disabled: los árboles proyectan sombra pero no reciben la de sus vecinos; esa sombra se
// recalculaba al mover la cámara y hacía parpadear las copas
render_mode cull_disabled, shadows_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float viento = 0.0;
varying vec4 v_custom;

// Durante un combate, lo que queda dentro de la arena (árboles, arbustos, pasto alto) se vuelve
// casi transparente para que no tape a las ánimas (main.gd fija la zona y el desvanecido).
global uniform vec4 arena_zona;
global uniform float arena_fade;
varying vec3 v_org;

bool tapa_arena(vec2 fc) {
	if (arena_fade <= 0.0 || arena_zona.z <= arena_zona.x) return false;
	if (v_org.x < arena_zona.x || v_org.x > arena_zona.z || v_org.z < arena_zona.y || v_org.z > arena_zona.w) return false;
	// trama 4x4: a más desvanecido, menos puntos quedan (hasta 1 de cada 4)
	int ix = int(mod(fc.x, 4.0));
	int iy = int(mod(fc.y, 4.0));
	const float B[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (B[iy * 4 + ix] + 0.5) / 16.0 > 1.0 - 0.75 * arena_fade;
}

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_org = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	if (viento > 0.0) {
		float alto = 1.0 - UV.y;   // el pie queda quieto
		float o = sin(TIME * 1.7 + v_org.x * 0.9 + v_org.z * 0.7) + 0.35 * sin(TIME * 3.1 + v_org.x * 2.3);
		VERTEX.x += o * viento * alto * alto;
	}
}

void fragment() {
	if (tapa_arena(FRAGCOORD.xy)) discard;
	vec2 uv = UV;
	if (v_custom.a > 0.5) uv.x = 1.0 - uv.x;
	vec4 c = texture(tex, uv);
	ALBEDO = c.rgb * v_custom.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 0.72, 0.7, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
