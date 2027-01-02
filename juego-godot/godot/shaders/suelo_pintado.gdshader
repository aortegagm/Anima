// Suelo en estilo pintado (prueba): el dibujo del mapa (una casilla = 32 puntos) da el color y dice
// dónde hay camino; encima va una textura de pinceladas que se repite (pasto o tierra), así de cerca
// se ven trazos y no cuadraditos. El color queda algo más vivo y cálido.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D base : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D det_pasto : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D det_tierra : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 casillas = vec2(30.0, 24.0);   // tamaño del plano en casillas (repite el detalle)
uniform vec4 color_fijo = vec4(0.0);        // si a > 0: sin dibujo del mapa, este color (pasto de afuera)

varying vec2 v_mundo;

void vertex() {
	v_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 c = color_fijo.a > 0.0 ? color_fijo.rgb : texture(base, UV).rgb;
	// camino: tonos tierra (más rojo que verde)
	float tierra = smoothstep(0.0, 0.08, c.r - c.g);
	vec2 q = v_mundo / 2.6;
	vec3 dp = texture(det_pasto, q).rgb;
	vec3 dp2 = texture(det_pasto, q * 0.37 + 0.3).rgb;
	vec3 dt = texture(det_tierra, v_mundo / 2.0).rgb;
	vec3 det = mix(dp * 0.6 + dp2 * 0.4, dt, tierra);
	vec3 col = c * (0.3 + det * 1.25);
	// pasto: verde más profundo (el dibujo del mapa es verde limón), con la luz cálida encima
	col = mix(col, col * vec3(0.78, 0.86, 0.7), 1.0 - tierra);
	col = mix(col, col * vec3(1.0, 0.95, 0.85), tierra * 0.5);
	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
