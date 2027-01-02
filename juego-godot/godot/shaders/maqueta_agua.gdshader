shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;
// El mar (y el lago) de la maqueta de la región: más claro donde hay poca agua, espuma que late en la
// orilla, olitas y destellos que se mueven. La altura del fondo sale de la misma imagen del terreno.

uniform sampler2D alto : filter_linear, repeat_disable;
uniform float t = 0.0;

varying vec2 v_mapa;   // posición en el mapa, 0..1

float h_fondo(vec2 uv) {
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return -0.9;
	vec4 c = texture(alto, uv);
	return (c.r * 255.0 * 256.0 + c.g * 255.0) / 65535.0 * 5.0 - 1.0;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_mapa = w.xz / vec2(32.0, 24.0);
	VERTEX.y += (sin(w.x * 1.7 + t * 1.3) + sin(w.z * 2.3 - t * 1.1)) * 0.012;
}

void fragment() {
	float h = h_fondo(v_mapa);
	float prof = clamp(-h / 0.75, 0.0, 1.0);
	vec3 bajo = vec3(0.36, 0.7, 0.8);
	vec3 medio = vec3(0.15, 0.4, 0.7);
	vec3 hondo = vec3(0.07, 0.18, 0.44);
	vec3 col = mix(bajo, medio, smoothstep(0.0, 0.35, prof));
	col = mix(col, hondo, smoothstep(0.35, 1.0, prof));
	// olitas en pixel: vetas claras que se mueven despacio
	vec2 q = floor(v_mapa * vec2(320.0, 240.0));
	float ola = sin(q.x * 0.21 + q.y * 0.07 + t * 1.2) * sin(q.y * 0.33 - t * 0.9);
	col += step(0.9, ola) * 0.05;
	// destellos
	vec2 cel = floor(v_mapa * vec2(320.0, 240.0) + vec2(t * 0.6, t * 0.25));
	float d = hash(cel);
	float brilla = step(0.993, d) * (0.5 + 0.5 * sin(t * 3.0 + d * 40.0));
	col += brilla * 0.35;
	// espuma en la orilla: una franja que late hacia afuera
	float orilla = 1.0 - smoothstep(0.0, 0.1, -h);
	float banda = step(0.55, sin(-h * 60.0 - t * 2.4) * 0.5 + 0.5) * (1.0 - smoothstep(0.02, 0.16, -h));
	col = mix(col, vec3(0.95, 0.98, 1.0), clamp(orilla * 0.9 + banda * 0.45, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = mix(0.55, 0.92, smoothstep(0.0, 0.6, prof));
	ROUGHNESS = 0.4;
	METALLIC = 0.0;
	SPECULAR = 0.35;
}
