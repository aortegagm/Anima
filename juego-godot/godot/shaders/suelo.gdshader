shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Suelo de afuera: la pintura del mapa, con manchones grandes de pasto más claro, más oscuro y más
// seco encima (en coordenadas del mundo). Así no se nota que el pasto es el mismo cuadrito repetido.

uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec2 escala = vec2(1.0);
uniform vec4 tinte : source_color = vec4(0.86, 0.88, 0.86, 1.0);

varying vec2 v_w;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 c = texture(tex, UV * escala).rgb * tinte.rgb;
	float n = texture(ruido, v_w * 0.045).r;
	float n2 = texture(ruido, v_w * 0.13 + vec2(0.37, 0.71)).r;
	float verde = smoothstep(0.02, 0.1, c.g - max(c.r, c.b));   // solo el pasto cambia de tono
	vec3 var = mix(vec3(0.84, 0.9, 0.8), vec3(1.08, 1.07, 0.94), n);
	var = mix(var, var * vec3(1.12, 1.04, 0.78), smoothstep(0.62, 0.8, n2) * 0.55);   // manchones secos
	c = mix(c, c * var, verde);
	c *= mix(0.94, 1.04, n2);
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
