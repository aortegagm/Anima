// Dibujo de pixel art parado dentro del mundo 3D (personajes, ánimas, árboles, faroles).
// Píxel nítido y parejo aunque la perspectiva lo deje en tamaños no enteros; recorte de alfa para
// que tape bien y proyecte sombra con su silueta; luz como si mirara hacia arriba (igual que el suelo).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tex : source_color, filter_linear, repeat_disable;
uniform float flash = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool flip = false;
uniform bool decor = false;   // adorno del mapa (no personajes): se desvanece dentro de la arena

// Durante un combate, lo que queda dentro de la arena (árboles, arbustos, pasto alto) se vuelve
// casi transparente para que no tape a las ánimas (main.gd fija la zona y el desvanecido).
global uniform vec4 arena_zona;
global uniform float arena_fade;
varying vec3 v_org;
#include "res://shaders/ver_jug.gdshaderinc"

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
	v_org = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

void fragment() {
	if (decor && tapa_arena(FRAGCOORD.xy)) discard;
	if (decor && tapa_jug(VERTEX, FRAGCOORD.xy, VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE)) discard;
	vec2 uv = UV;
	if (flip) uv.x = 1.0 - uv.x;
	vec2 sz = vec2(textureSize(tex, 0));
	vec2 px = uv * sz;
	vec2 w = max(fwidth(px), vec2(1e-4));
	vec2 f = fract(px);
	px = floor(px) + 0.5 + clamp((f - 0.5) / w, -0.5, 0.5);
	vec4 c = texture(tex, px / sz);
	ALBEDO = mix(c.rgb * tint.rgb, vec3(1.0), flash);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 0.72, 0.7, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = vec3(flash) * 0.8;
}
