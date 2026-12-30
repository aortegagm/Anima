// Dibujo de pixel art parado dentro del mundo 3D (personajes, ánimas, árboles, faroles).
// Píxel nítido y parejo aunque la perspectiva lo deje en tamaños no enteros; recorte de alfa para
// que tape bien y proyecte sombra con su silueta; luz como si mirara hacia arriba (igual que el suelo).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tex : source_color, filter_linear, repeat_disable;
uniform float flash = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool flip = false;

void fragment() {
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
