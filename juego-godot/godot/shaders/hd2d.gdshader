// Aspecto «HD-2D» (como Octopath Traveler), con los mismos valores que el posproceso del
// juego original en three.js (js/world3d.js): desenfoque tipo maqueta arriba y abajo,
// brillo suave en lo claro, curva ACES, sombras frías / luces cálidas, más saturación,
// bruma a lo lejos, rayos de sol y viñeta. Se aplica a la imagen ya ampliada (1080p),
// así el desenfoque es suave mientras el pixel art queda nítido en la zona enfocada.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float focus = 0.56;     // altura enfocada (0 = arriba, 1 = abajo)
uniform float dof = 1.0;
uniform float exposure = 0.95;
uniform float rays = 1.0;
uniform bool pintado = false;  // prueba de estilo pintado: color más vivo y cálido, menos contraste
uniform bool lite = false;    // celular en calidad baja: sin desenfoque ni brillo (muchas lecturas por píxel)
uniform vec3 fog_col = vec3(0.72, 0.83, 0.94);

vec3 to_lin(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); }
vec3 to_srgb(vec3 c) { return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c)); }
vec3 aces(vec3 x) { return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	float dy = uv.y - focus;
	// arriba (lejos) desenfoca más que abajo (cerca), como en el original
	float blur = smoothstep(0.16, 0.55, abs(dy)) * (dy < 0.0 ? 3.2 : 1.8) * (res.x / 900.0) * dof;
	vec3 col = to_lin(texture(screen_tex, uv).rgb);
	if (blur > 0.05 && !lite) {
		float w = 1.0;
		for (int i = 1; i < 8; i++) {
			float a = float(i) * 2.39996;
			float r = sqrt(float(i)) / 2.65;
			col += to_lin(texture(screen_tex, uv + vec2(cos(a), sin(a)) * r * blur / res).rgb);
			w += 1.0;
		}
		col /= w;
	}
	// brillo: lo muy claro se derrama un poco alrededor
	vec3 bl = vec3(0.0);
	for (int i = 0; i < (lite ? 0 : 4); i++) {
		float a = float(i) * 1.5708 + 0.785;
		vec3 s = texture(screen_tex, uv + vec2(cos(a), sin(a)) * 9.0 / res).rgb;
		bl += max(s * s - 0.8, 0.0);
	}
	col += bl * 0.44;
	// rayos de sol diagonales, muy suaves, más fuertes arriba
	float ray = pow(max(0.0, sin((uv.x * 1.3 + uv.y * 0.75) * 9.0 + TIME * 0.15)), 10.0);
	ray += 0.6 * pow(max(0.0, sin((uv.x * 1.3 + uv.y * 0.75) * 15.0 - TIME * 0.1 + 1.7)), 14.0);
	col += vec3(1.0, 0.85, 0.55) * ray * 0.05 * rays * (1.0 - uv.y);
	col = aces(col * exposure);
	// bruma azulada a lo lejos (arriba)
	col = mix(col, fog_col, 0.09 * pow(1.0 - uv.y, 2.2));
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, col * vec3(0.9, 0.96, 1.12), (1.0 - l) * 0.3);   // sombras frías
	col = mix(col, col * vec3(1.06, 1.0, 0.92), l * 0.25);          // luces cálidas
	if (pintado) {
		col = mix(vec3(l), col, 1.03);                                  // color vivo, sin exagerar
		col *= vec3(1.03, 1.0, 0.9);                                    // tarde cálida
		col = clamp((col - 0.5) * 1.06 + 0.49, 0.0, 1.0);
	} else {
		col = mix(vec3(l), col, 0.86);                                  // color algo más apagado y terroso
		col *= vec3(1.04, 1.0, 0.93);                                   // luz de tarde, cálida
		col = clamp((col - 0.5) * 1.1 + 0.5, 0.0, 1.0);                // más contraste
	}
	vec2 q = uv - 0.5;
	col *= 1.0 - dot(q, q) * 0.75;                                   // viñeta
	COLOR = vec4(to_srgb(clamp(col, 0.0, 1.0)), 1.0);
}
