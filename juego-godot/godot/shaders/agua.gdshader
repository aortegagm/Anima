// Agua animada sobre el dibujo del suelo: reflejos que se mueven, ondas más oscuras y destellos,
// en píxeles de 1/16 de casilla para que combine con el pixel art.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float noche = 0.0;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float h(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = floor(wp.xz * 16.0) / 16.0;
	float t = TIME;
	float w = sin(p.x * 4.2 + t * 1.5 + sin(p.y * 2.6 + t * 0.9) * 1.4) * sin(p.y * 5.5 - t * 1.1 + p.x * 0.8);
	float luz = step(0.62, w);                 // crestas claras
	float sombra = step(w, -0.7);              // valles algo más oscuros
	vec2 celda = floor(p * 3.0);
	float destello = step(0.992, h(celda + floor(t * 1.5 + h(celda) * 3.0)));
	vec3 col = vec3(0.1, 0.25, 0.45);
	float a = sombra * 0.16;
	if (luz > 0.5) { col = vec3(0.8, 0.94, 1.0); a = 0.42; }
	if (destello > 0.5) { col = vec3(1.0); a = 0.85; }
	ALBEDO = col;
	ALPHA = a * (1.0 - 0.45 * noche);
}
