// Ver a través (como en el juego original): si una casa o un árbol queda entre la cámara y tu
// personaje, se abre un círculo casi transparente a su alrededor para que veas por dónde caminas.
// main.gd fija cada cuadro la posición del personaje (xyz, en el mundo) y si está activo (w).
global uniform vec4 jug_ver;

// true si este punto se descarta; vpos = VERTEX (posición en la vista) del fragmento
bool tapa_jug(vec3 vpos, vec2 fc, mat4 view, mat4 proj, vec2 vp) {
	if (jug_ver.w <= 0.0) return false;
	vec3 pv = (view * vec4(jug_ver.xyz, 1.0)).xyz;
	if (vpos.z < pv.z + 0.35) return false;          // solo lo que está más cerca de la cámara que tú
	vec4 a = proj * vec4(pv, 1.0);
	vec4 b = proj * vec4(vpos, 1.0);
	vec2 d = b.xy / b.w - a.xy / a.w;
	d.x *= vp.x / vp.y;
	float r = length(d);
	float k = 1.0 - smoothstep(0.34, 0.52, r);       // 1 en el centro, 0 fuera del círculo
	if (k <= 0.0) return false;
	int ix = int(mod(fc.x, 4.0));
	int iy = int(mod(fc.y, 4.0));
	const float B[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (B[iy * 4 + ix] + 0.5) / 16.0 > 1.0 - 0.8 * k * jug_ver.w;    // quedan ~2 de cada 10 puntos
}
