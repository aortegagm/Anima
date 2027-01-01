// Igual que sprite3d.gdshader, pero para muchos dibujos iguales de una vez (árboles, arbustos, flores):
// cada copia trae su tinte (rgb) y si va volteada (a) en INSTANCE_CUSTOM.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tex : source_color, filter_linear, repeat_disable;
varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 uv = UV;
	if (v_custom.a > 0.5) uv.x = 1.0 - uv.x;
	vec2 sz = vec2(textureSize(tex, 0));
	vec2 px = uv * sz;
	vec2 w = max(fwidth(px), vec2(1e-4));
	vec2 f = fract(px);
	px = floor(px) + 0.5 + clamp((f - 0.5) / w, -0.5, 0.5);
	vec4 c = texture(tex, px / sz);
	ALBEDO = c.rgb * v_custom.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 0.72, 0.7, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
