// Luciérnagas de noche (como el original): puntitos verde amarillos que flotan sobre el pasto y se
// encienden y apagan. Cada copia tiene su fase en INSTANCE_CUSTOM.r; todo se mueve aquí (sin código).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float noche = 0.0;      // 0 de día (no se ven), 1 de noche
uniform sampler2D tex : source_color, filter_linear;
varying float v_on;

void vertex() {
	float ph = INSTANCE_CUSTOM.r * 6.2832;
	float t = TIME * 0.55 + ph;
	vec3 o = vec3(sin(t * 0.9) * 0.55 + sin(t * 2.1) * 0.15, sin(t * 1.3) * 0.25 + 0.15, cos(t * 0.7) * 0.5);
	// que mire siempre a la cámara
	vec3 centro = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz + o;
	vec3 der = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 arr = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 w = centro + der * VERTEX.x + arr * VERTEX.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	v_on = 0.2 + 0.8 * pow(0.5 + 0.5 * sin(TIME * (1.6 + INSTANCE_CUSTOM.g) + ph * 3.0), 1.5);
}

void fragment() {
	// núcleo chico y brillante + halo suave
	float d = length(UV - 0.5) * 2.0;
	float nucleo = smoothstep(0.16, 0.0, d);
	float halo = pow(max(0.0, 1.0 - d), 2.2) * 0.55;
	ALBEDO = (vec3(1.0, 1.0, 0.75) * nucleo * 3.0 + vec3(0.7, 1.0, 0.35) * halo * 1.4) * v_on * noche;
	ALPHA = 1.0;
}
