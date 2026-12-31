class_name Efectos3D
extends Node3D
## Ataques hechos de nuevo para el mundo 3D (prueba 5): partículas con brillo, luz que ilumina el suelo
## y a los personajes, humo, gotas con gravedad, tajos que barren el aire, ondas en el suelo.
## Todo con nodos propios de Godot (CPUParticles3D) para que también ande en el celular. La luz de los
## ataques va pintada (LuzFalsa): una luz real nueva daba un tirón en el celular cada vez que aparecía.

var mundo: Mundo3D
var main: Node
var rng := RandomNumberGenerator.new()
var quad: QuadMesh
var _m := {}
var colas: Array = []      # llamitas que siguen a un ánima (cola de Ignito)

const FUEGO := [Color(1, 0.86, 0.45, 1), Color(1, 0.55, 0.16, 0.95), Color(0.85, 0.25, 0.08, 0.7), Color(0.4, 0.08, 0.04, 0.0)]
const AGUA := [Color(0.95, 1, 1, 1), Color(0.6, 0.85, 1, 0.9), Color(0.25, 0.55, 0.95, 0.0)]

func _ready() -> void:
	rng.seed = 23
	quad = QuadMesh.new()
	quad.size = Vector2(1, 1)

# ---------------------------------------------------------------- piezas
## Godot borra el programa de dibujo de un tipo de material cuando ya no queda ningún material de ese
## tipo, y lo vuelve a armar la próxima vez. En el celular armarlo tarda 100-150 ms: era el tirón al
## empezar cada chorro, aunque fuera el segundo. Aquí se guarda una copia de cada tipo para siempre.
static var _vivos := {}
static func vivo(m: BaseMaterial3D) -> void:
	var k := "%d %d %d %d %s %d %s %s %d %s" % [m.transparency, m.blend_mode, m.shading_mode, m.cull_mode, m.no_depth_test,
		m.billboard_mode, m.billboard_keep_scale, m.vertex_color_use_as_albedo, m.texture_filter, m.disable_receive_shadows]
	if not _vivos.has(k):
		_vivos[k] = m.duplicate()

func grad(cols: Array, offs: Array = []) -> Gradient:
	var g := Gradient.new()
	var n := cols.size()
	g.offsets = PackedFloat32Array(offs if offs.size() == n else range(n).map(func(i): return float(i) / max(1, n - 1)))
	g.colors = PackedColorArray(cols)
	return g

func curva(pts: Array) -> Curve:
	var c := Curve.new()
	c.max_value = 3.0
	for p in pts:
		c.add_point(p)
	return c

func pmat(tex: String, add := true, frames := 1) -> StandardMaterial3D:
	var k := "%s_%s_%d" % [tex, add, frames]
	if not _m.has(k):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if add:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = mundo.tex3(tex)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		m.disable_receive_shadows = true
		if frames > 1:
			m.particles_anim_h_frames = frames
			m.particles_anim_v_frames = 1
			m.particles_anim_loop = false
		_m[k] = m
	return _m[k]

func _parts(o: Dictionary) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = quad
	var frames: int = o.get("frames", 1)
	p.material_override = pmat(o.get("tex", "fx_glow"), o.get("add", true), frames)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = int(o.get("n", 12))
	p.lifetime = o.get("life", 0.5)
	p.randomness = 0.4
	p.local_coords = false
	var r: float = o.get("r", 0.08)
	if o.has("ring"):
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_axis = Vector3.UP
		p.emission_ring_radius = o.ring
		p.emission_ring_inner_radius = o.ring * 0.7
		p.emission_ring_height = 0.0
	else:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = r
	p.direction = o.get("dir", Vector3.UP)
	p.spread = o.get("spread", 180.0)
	var v: Vector2 = o.get("v", Vector2(1, 2))
	p.initial_velocity_min = v.x
	p.initial_velocity_max = v.y
	p.gravity = o.get("g", Vector3.ZERO)
	var dmp: float = o.get("damp", 0.0)
	p.damping_min = dmp * 0.7
	p.damping_max = dmp
	var rad: float = o.get("radial", 0.0)
	p.radial_accel_min = rad
	p.radial_accel_max = rad
	var s: Vector2 = o.get("s", Vector2(0.2, 0.4))
	p.scale_amount_min = s.x
	p.scale_amount_max = s.y
	p.scale_amount_curve = o.get("curve", curva([Vector2(0, 1), Vector2(1, 0.2)]))
	p.color_ramp = o.get("grad", grad([Color.WHITE, Color(1, 1, 1, 0)]))
	p.angle_min = -180.0
	p.angle_max = 180.0
	if frames > 1:
		p.anim_speed_min = 1.0
		p.anim_speed_max = 1.0
	return p

## estallido de partículas de una vez
func burst(pos: Vector3, o: Dictionary) -> CPUParticles3D:
	var p := _parts(o)
	p.one_shot = true
	p.explosiveness = o.get("expl", 0.92)
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(p.lifetime + 0.6).timeout.connect(p.queue_free)
	return p

## emisor continuo (estelas): queda como hijo de 'parent' pero sus partículas quedan en el mundo
func trail(parent: Node3D, o: Dictionary) -> CPUParticles3D:
	var p := _parts(o)
	p.explosiveness = 0.0
	parent.add_child(p)
	p.emitting = true
	return p

func _bill(tex: String, col: Color, size: float, add := true, encima := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = mundo.tex3(tex)
	m.albedo_color = col
	m.disable_receive_shadows = true
	m.no_depth_test = encima
	Efectos3D.vivo(m)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * size
	return mi

## destello que crece y se apaga
func glow(pos: Vector3, col: Color, size: float, life: float, grow := 1.6, tex := "fx_glow") -> MeshInstance3D:
	var mi := _bill(tex, col, size)
	mi.position = pos
	add_child(mi)
	var m: StandardMaterial3D = mi.material_override
	var tw := create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3.ONE * size * grow, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(m, "albedo_color:a", 0.0, life).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)
	return mi

## Luz pintada: un brillo cálido sobre el suelo, debajo del punto, que se suma a lo que hay.
## Tiene los mismos nombres que una luz real (light_energy, light_color, omni_range) para usarla igual.
class LuzFalsa:
	extends Node3D
	var mat := StandardMaterial3D.new()
	var pool := MeshInstance3D.new()
	var light_color := Color.WHITE:
		set(v):
			light_color = v
			_upd()
	var light_energy := 1.0:
		set(v):
			light_energy = v
			_upd()
	var omni_range := 3.0:
		set(v):
			omni_range = v
			_upd()
	var shadow_enabled := false
	func _init(tex: Texture2D) -> void:
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		q.orientation = PlaneMesh.FACE_Y
		pool.mesh = q
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_texture = tex
		Efectos3D.vivo(mat)
		pool.material_override = mat
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pool.top_level = true
		add_child(pool)
		_upd()
	func _upd() -> void:
		mat.albedo_color = Color(light_color.r, light_color.g, light_color.b, clampf(light_energy * 0.11, 0.0, 0.65))
		pool.scale = Vector3.ONE * omni_range * 1.2
	func _ready() -> void:
		_process(0.0)
	func _process(_dt: float) -> void:
		var g := global_position
		pool.global_position = Vector3(g.x, 0.035, g.z + 0.2)
		pool.visible = is_visible_in_tree()

func _luz_nueva() -> LuzFalsa:
	return LuzFalsa.new(mundo.tex3("brillo"))

func luz(pos: Vector3, col: Color, energy: float, rango: float, life: float) -> LuzFalsa:
	var o := _luz_nueva()
	o.position = pos
	o.light_color = col
	o.light_energy = energy
	o.omni_range = rango
	o.shadow_enabled = false
	add_child(o)
	var tw := create_tween()
	tw.tween_property(o, "light_energy", 0.0, life).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(o.queue_free)
	return o

## onda plana en el suelo
func onda(pos: Vector3, col: Color, r0: float, r1: float, life: float, tex := "fx_anillo", add := true) -> void:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	qm.orientation = PlaneMesh.FACE_Y
	mi.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = mundo.tex3(tex)
	m.albedo_color = col
	Efectos3D.vivo(m)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(pos.x, 0.04, pos.z)
	mi.scale = Vector3(r0, 1, r0 * 0.9)
	add_child(mi)
	var tw := create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3(r1, 1, r1 * 0.9), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, life).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)

## cinta que mira a la cámara (tajos, chorro): se redibuja cada cuadro
class Cinta:
	extends MeshInstance3D
	var im := ImmediateMesh.new()
	func _init(tex: Texture2D, add := true) -> void:
		mesh = im
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if add:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = true
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		Efectos3D.vivo(m)
		material_override = m
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# pts: puntos centrales; w: ancho en cada uno; u: coordenada a lo largo; side: hacia dónde se abre
	func trazar(pts: Array, w: Array, u: Array, col: Color, fwd: Vector3) -> void:
		im.clear_surfaces()
		if pts.size() < 2:
			return
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in pts.size():
			var a: Vector3 = pts[maxi(i - 1, 0)]
			var b: Vector3 = pts[mini(i + 1, pts.size() - 1)]
			var side := (b - a).cross(fwd).normalized() * float(w[i]) * 0.5
			im.surface_set_color(col)
			im.surface_set_uv(Vector2(u[i], 0))
			im.surface_add_vertex(pts[i] + side)
			im.surface_set_color(col)
			im.surface_set_uv(Vector2(u[i], 1))
			im.surface_add_vertex(pts[i] - side)
		im.surface_end()

func _cinta(tex: String, add := true) -> Cinta:
	var c := Cinta.new(mundo.tex3(tex), add)
	add_child(c)
	return c

# ---------------------------------------------------------------- posiciones
func hacia_cam() -> Vector3:
	return mundo.cam3.global_transform.basis.z

func cuerpo(a: Actor, h := 20.0) -> Vector3:
	return mundo.to3(a.position + a.slide, h + a.hop) + hacia_cam() * 0.35

func boca(a: Actor) -> Vector3:
	var dx := 17.0 if a.view == "lado" else -17.0
	return mundo.to3(a.position + a.slide + Vector2(dx, 0), 23.0 + a.hop) + hacia_cam() * 0.45

func pies(a: Actor) -> Vector3:
	return mundo.to3(a.position + a.slide)

func _frame() -> float:
	await get_tree().process_frame
	return get_process_delta_time()

# ---------------------------------------------------------------- golpes comunes
func explosion(p: Vector3, s := 1.0) -> void:
	glow(p, Color(1, 0.9, 0.65, 0.85), 1.0 * s, 0.2, 2.0)
	glow(p, Color(1, 0.5, 0.18, 0.6), 1.8 * s, 0.4, 1.5)
	burst(p, {"tex": "fx_impacto", "n": 1, "life": 0.2, "v": Vector2(0, 0), "s": Vector2(1.6, 1.9) * s, "grad": grad([Color(1, 1, 0.9, 1), Color(1, 0.7, 0.3, 0)])})
	burst(p, {"tex": "fx_llama", "frames": 8, "n": int(26 * s), "life": 0.6, "r": 0.25 * s, "v": Vector2(1.2, 3.6) * s, "damp": 3.0, "g": Vector3(0, 2.5, 0), "s": Vector2(0.55, 1.0) * s, "grad": grad(FUEGO)})
	burst(p, {"tex": "fx_chispa", "n": int(22 * s), "life": 0.75, "v": Vector2(3.0, 7.5) * s, "g": Vector3(0, -9, 0), "damp": 1.0, "s": Vector2(0.1, 0.2), "curve": curva([Vector2(0, 1), Vector2(1, 0.4)]), "grad": grad([Color(1, 1, 0.9, 1), Color(1, 0.6, 0.2, 1), Color(1, 0.3, 0.1, 0)])})
	burst(p + Vector3(0, 0.2, 0), {"tex": "fx_humo", "add": false, "n": int(8 * s), "life": 1.3, "expl": 0.6, "r": 0.3 * s, "v": Vector2(0.3, 1.0), "damp": 1.0, "g": Vector3(0, 1.0, 0), "s": Vector2(0.7, 1.2) * s, "curve": curva([Vector2(0, 0.5), Vector2(1, 1.4)]), "grad": grad([Color(0.62, 0.56, 0.52, 0.0), Color(0.6, 0.55, 0.52, 0.42), Color(0.75, 0.73, 0.75, 0.0)], [0.0, 0.15, 1.0])})
	burst(p, {"tex": "fx_glow", "n": 10, "life": 1.1, "expl": 0.5, "v": Vector2(1.0, 3.0), "g": Vector3(0, -2.5, 0), "s": Vector2(0.06, 0.12), "grad": grad([Color(1, 0.9, 0.5, 1), Color(1, 0.4, 0.1, 0)])})
	onda(Vector3(p.x, 0, p.z - 0.3), Color(1, 0.6, 0.25, 0.9), 0.3, 2.2 * s, 0.5)
	luz(p, Color(1, 0.6, 0.25), 4.0 * s, 5.0 * s, 0.55)

func golpe(p: Vector3, col := Color(1, 1, 0.92), s := 1.0) -> void:
	burst(p, {"tex": "fx_impacto", "n": 1, "life": 0.16, "v": Vector2(0, 0), "s": Vector2(1.2, 1.4) * s, "grad": grad([col, Color(col.r, col.g, col.b, 0)])})
	glow(p, Color(col.r, col.g, col.b, 0.7), 1.0 * s, 0.16, 1.8)
	burst(p, {"tex": "fx_chispa", "n": int(16 * s), "life": 0.45, "v": Vector2(3.0, 6.5) * s, "damp": 6.0, "s": Vector2(0.1, 0.18), "grad": grad([Color.WHITE, col, Color(col.r, col.g, col.b, 0)])})

func polvo(a: Actor, n := 7, col := Color(0.78, 0.68, 0.52)) -> void:
	burst(pies(a) + Vector3(0, 0.15, 0.1), {"tex": "fx_humo", "add": false, "n": n, "life": 0.6, "r": 0.25, "dir": Vector3.UP, "spread": 70.0, "v": Vector2(0.6, 1.6), "damp": 3.0, "g": Vector3(0, 0.4, 0), "s": Vector2(0.35, 0.6), "curve": curva([Vector2(0, 0.6), Vector2(1, 1.3)]), "grad": grad([Color(col.r, col.g, col.b, 0.6), Color(col.r, col.g, col.b, 0)])})

func liberar(a: Actor) -> void:
	var p := cuerpo(a, 14)
	glow(p, Color(0.85, 0.95, 1, 1), 1.6, 0.35, 2.2)
	burst(p, {"tex": "fx_chispa", "n": 22, "life": 0.7, "v": Vector2(1.5, 3.5), "damp": 3.0, "s": Vector2(0.1, 0.2), "grad": grad([Color.WHITE, Color(0.6, 0.85, 1, 1), Color(0.5, 0.7, 1, 0)])})
	onda(pies(a), Color(0.75, 0.9, 1, 0.9), 0.3, 1.8, 0.5)
	luz(p, Color(0.8, 0.9, 1), 3.0, 4.0, 0.5)

# ---------------------------------------------------------------- ataques
## Ascua: carga en la boca, bola de fuego con estela que ilumina el suelo, explosión.
## Si dst es null, la bola sigue de largo hasta 'miss' (un punto del mundo) y explota en el suelo.
func ascua(src: Actor, dst: Actor, dur := 0.42, miss := Vector3.ZERO) -> void:
	var a0 := boca(src)
	glow(a0, Color(1, 0.65, 0.25, 1), 0.5, 0.22, 2.4)
	burst(a0, {"tex": "fx_glow", "n": 16, "life": 0.22, "r": 0.9, "v": Vector2(0, 0), "radial": -22.0, "s": Vector2(0.1, 0.2), "grad": grad([Color(1, 0.9, 0.5, 0), Color(1, 0.7, 0.3, 1), Color(1, 1, 0.8, 1)])})
	luz(a0, Color(1, 0.6, 0.25), 2.0, 3.0, 0.3)
	await main.wait(0.15)
	var b := Node3D.new()
	add_child(b)
	b.position = boca(src)
	var core := _bill("fx_glow", Color(1, 0.55, 0.18, 0.95), 1.15)
	b.add_child(core)
	var core2 := _bill("fx_glow", Color(1, 0.9, 0.6, 1), 0.5)
	b.add_child(core2)
	var t_fire := trail(b, {"tex": "fx_llama", "frames": 8, "n": 50, "life": 0.4, "r": 0.14, "v": Vector2(0.2, 0.7), "g": Vector3(0, 2.2, 0), "s": Vector2(0.45, 0.8), "grad": grad(FUEGO)})
	var t_spark := trail(b, {"tex": "fx_glow", "n": 18, "life": 0.6, "v": Vector2(0.4, 1.4), "g": Vector3(0, -3, 0), "s": Vector2(0.05, 0.1), "grad": grad([Color(1, 0.9, 0.5, 1), Color(1, 0.4, 0.1, 0)])})
	var t_smoke := trail(b, {"tex": "fx_humo", "add": false, "n": 8, "life": 0.7, "v": Vector2(0.1, 0.4), "g": Vector3(0, 0.8, 0), "s": Vector2(0.25, 0.45), "curve": curva([Vector2(0, 0.6), Vector2(1, 1.3)]), "grad": grad([Color(0.65, 0.6, 0.56, 0.0), Color(0.65, 0.6, 0.56, 0.22), Color(0.8, 0.78, 0.78, 0.0)], [0.0, 0.25, 1.0])})
	var l := _luz_nueva()
	l.light_color = Color(1, 0.6, 0.25)
	l.light_energy = 2.6
	l.omni_range = 3.4
	b.add_child(l)
	var start := b.position
	var t := 0.0
	var end := miss
	while t < dur:
		t += await _frame()
		var k := clampf(t / dur, 0.0, 1.0)
		if dst:
			end = cuerpo(dst)
		var p := start.lerp(end, k) + Vector3(0, sin(k * PI) * 0.35, 0)
		b.position = p
		var fl := 1.0 + 0.15 * sin(t * 60.0)
		core.scale = Vector3.ONE * 1.15 * fl
		l.light_energy = 2.6 * fl
	t_fire.emitting = false
	t_spark.emitting = false
	t_smoke.emitting = false
	core.visible = false
	core2.visible = false
	l.visible = false
	get_tree().create_timer(1.2).timeout.connect(b.queue_free)
	explosion(end, 1.0 if dst else 0.8)

## Burbuja: pompa translúcida que se bambolea en el aire y revienta en gotas.
func burbuja(src: Actor, dst: Actor, dur := 0.55, arc := 0.6, size := 0.5) -> void:
	var b := _bill("fx_burbuja", Color(1, 1, 1, 0.95), size, false, false)
	add_child(b)
	var start := boca(src)
	b.position = start
	var tr := trail(b, {"tex": "fx_glow", "n": 10, "life": 0.3, "v": Vector2(0.1, 0.4), "s": Vector2(0.06, 0.12), "grad": grad([Color(0.8, 0.95, 1, 0.8), Color(0.5, 0.8, 1, 0)])})
	glow(start, Color(0.6, 0.85, 1, 0.8), 0.5, 0.2, 1.8)
	var t := 0.0
	var end := cuerpo(dst)
	var ph := rng.randf() * TAU
	while t < dur:
		t += await _frame()
		var k := clampf(t / dur, 0.0, 1.0)
		end = cuerpo(dst)
		var p := start.lerp(end, k) + Vector3(0, sin(k * PI) * arc + sin(t * 18.0 + ph) * 0.06, 0)
		b.position = p
		var wob := sin(t * 22.0 + ph) * 0.08
		b.scale = Vector3(size * (1.0 + wob), size * (1.0 - wob), size)
	tr.emitting = false
	b.visible = false
	get_tree().create_timer(0.5).timeout.connect(b.queue_free)
	glow(end, Color(0.85, 0.95, 1, 1), 0.6, 0.2, 2.2, "fx_anillo")
	glow(end, Color(0.5, 0.8, 1, 0.8), 0.9, 0.25, 1.4)
	burst(end, {"tex": "fx_gota", "add": false, "n": 14, "life": 0.55, "v": Vector2(1.5, 3.2), "g": Vector3(0, -9, 0), "s": Vector2(0.09, 0.15), "curve": curva([Vector2(0, 1), Vector2(1, 0.6)]), "grad": grad([Color(1, 1, 1, 1), Color(1, 1, 1, 0)], [0.7, 1.0])})
	luz(end, Color(0.5, 0.8, 1), 1.6, 2.5, 0.3)

## Chorro: rayo de agua que va de la boca al blanco (o al suelo si falla), con espuma, rocío y salpicón.
## partes: para el laboratorio de tirones; normalmente van todas.
func chorro(src: Actor, dst: Actor, dur := 1.0, miss := Vector3.ZERO, partes := ["cinta", "gotas", "brillo", "luz"]) -> void:
	var outer := _cinta("fx_agua", true)
	var inner := _cinta("fx_agua", true)
	var foam := _bill("fx_glow", Color(0.7, 0.9, 1, 0.7), 0.6)
	add_child(foam)
	var hit := Node3D.new()
	add_child(hit)
	var con_cinta: bool = "cinta" in partes
	var con_brillo: bool = "brillo" in partes
	foam.visible = con_brillo
	var spray := CPUParticles3D.new() if not "gotas" in partes else trail(hit, {"tex": "fx_gota", "add": false, "n": 40, "life": 0.6, "r": 0.15, "dir": Vector3(0, 1, 0.4), "spread": 70.0, "v": Vector2(2.0, 4.0), "g": Vector3(0, -9, 0), "s": Vector2(0.08, 0.15), "grad": grad([Color(1, 1, 1, 1), Color(1, 1, 1, 0)], [0.7, 1.0])})
	var mist := CPUParticles3D.new() if not "gotas" in partes else trail(hit, {"tex": "fx_glow", "n": 10, "life": 0.35, "r": 0.15, "v": Vector2(0.4, 1.0), "s": Vector2(0.25, 0.42), "curve": curva([Vector2(0, 0.6), Vector2(1, 1.4)]), "grad": grad([Color(0.5, 0.75, 1, 0.22), Color(0.5, 0.8, 1, 0)])})
	var l: Node3D = _luz_nueva() if "luz" in partes else Node3D.new()
	l.set("light_color", Color(0.5, 0.8, 1))
	l.set("light_energy", 1.6)
	l.set("omni_range", 3.0)
	hit.add_child(l)
	var t := 0.0
	var n := 14
	var ring_t := 0.0
	while t < dur:
		var dt: float = await _frame()
		t += dt
		var a := boca(src)
		var b := cuerpo(dst) if dst else miss
		var env := clampf(t / 0.08, 0.0, 1.0) * clampf((dur - t) / 0.12, 0.0, 1.0)
		var fwd := -mundo.cam3.global_transform.basis.z
		var pts: Array = []
		var w1: Array = []
		var w2: Array = []
		var u: Array = []
		var axis := b - a
		var side := axis.cross(fwd).normalized()
		for i in n:
			var k := float(i) / (n - 1)
			var wig := sin(k * 9.0 - t * 30.0) * 0.05 * env
			pts.append(a + axis * k + side * wig)
			var taper := 0.55 + 0.45 * sin(minf(k * 4.0, 1.0) * PI * 0.5)
			w1.append(0.55 * env * taper * (1.0 + 0.08 * sin(k * 20.0 - t * 40.0)))
			w2.append(0.22 * env * taper)
			u.append(k * axis.length() * 0.7 - t * 7.0)
		if con_cinta:
			outer.trazar(pts, w1, u, Color(0.45, 0.72, 1, 0.6), fwd)
			inner.trazar(pts, w2, u.map(func(x): return x * 1.3), Color(0.85, 0.95, 1, 0.7), fwd)
		foam.position = a
		foam.scale = Vector3.ONE * (0.55 + 0.12 * sin(t * 50.0)) * env
		hit.position = b
		ring_t -= dt
		if ring_t <= 0.0 and con_brillo:
			ring_t = 0.12
			glow(b, Color(0.7, 0.9, 1, 0.4 * env), 0.4, 0.18, 2.0, "fx_anillo")
			if not dst:
				onda(b, Color(0.55, 0.8, 1, 0.45), 0.3, 1.3, 0.4)
	spray.emitting = false
	mist.emitting = false
	l.visible = false
	outer.queue_free()
	inner.queue_free()
	foam.queue_free()
	get_tree().create_timer(0.8).timeout.connect(hit.queue_free)

## Zarpazo: tres tajos de luz que barren al rival en diagonal, chispas y golpe seco.
func zarpazo(src: Actor, dst: Actor) -> void:
	var right := src.view == "lado"
	var c := cuerpo(dst)
	var basis := mundo.cam3.global_transform.basis
	var rgt := basis.x * (1.0 if right else -1.0)
	var up := basis.y
	var fwd := -basis.z
	for k in 3:
		_tajo(c + rgt * (k - 1) * 0.32 + up * (k - 1) * 0.08, rgt, up, fwd, Color(1, 0.8, 0.5, 1), 1.6, 0.11, 0.4)
		await main.wait(0.035)
	golpe(c, Color(1, 0.95, 0.8), 1.0)
	luz(c, Color(1, 0.9, 0.7), 2.5, 3.0, 0.25)

func _tajo(c: Vector3, rgt: Vector3, up: Vector3, fwd: Vector3, col: Color, size: float, sweep: float, life: float) -> void:
	var cin := _cinta("fx_tajo", true)
	var core := _cinta("fx_tajo", true)
	var n := 12
	var t := 0.0
	while t < life:
		t += await _frame()
		var head := clampf(t / sweep, 0.0, 1.0)
		var tail := clampf((t - sweep * 0.5) / (life - sweep * 0.5), 0.0, 1.0)
		var fade := 1.0 - clampf((t - sweep) / (life - sweep), 0.0, 1.0)
		var pts: Array = []
		var w: Array = []
		var u: Array = []
		for i in n:
			var k := lerpf(tail, head, float(i) / (n - 1))
			# arco: de arriba-atrás a abajo-adelante
			var ang := lerpf(2.2, -0.6, k)
			pts.append(c + (rgt * cos(ang) * 0.55 + up * sin(ang) * 0.7 - rgt * 0.32) * size)
			w.append(0.62 * size * fade * (0.35 + 0.65 * sin(float(i) / (n - 1) * PI * 0.5 + 0.3)))
			u.append(float(i) / (n - 1))
		cin.trazar(pts, w, u, Color(col.r, col.g, col.b, col.a * fade), fwd)
		core.trazar(pts, w.map(func(x): return x * 0.38), u, Color(1, 1, 1, fade), fwd)
	cin.queue_free()
	core.queue_free()

## Colmillo ígneo: dos mandíbulas de fuego que se cierran sobre el rival y una gran explosión.
func colmillo(src: Actor, dst: Actor) -> void:
	var c := cuerpo(dst)
	var basis := mundo.cam3.global_transform.basis
	var fwd := -basis.z
	var up := basis.y
	var rgt := basis.x
	glow(c, Color(1, 0.5, 0.2, 0.8), 1.4, 0.2, 1.3)
	_mandibula(c, rgt, up, fwd, 1.0)
	_mandibula(c, rgt, up, fwd, -1.0)
	await main.wait(0.13)
	explosion(c, 1.5)
	golpe(c, Color(1, 0.85, 0.5), 1.5)

func _mandibula(c: Vector3, rgt: Vector3, up: Vector3, fwd: Vector3, s: float) -> void:
	var cin := _cinta("fx_tajo", true)
	var core := _cinta("fx_tajo", true)
	var n := 14
	var t := 0.0
	var life := 0.3
	while t < life:
		t += await _frame()
		var k := clampf(t / 0.13, 0.0, 1.0)
		var close := 1.0 - k * k
		var fade := 1.0 - clampf((t - 0.13) / (life - 0.13), 0.0, 1.0)
		var pts: Array = []
		var w: Array = []
		var u: Array = []
		for i in n:
			var q := float(i) / (n - 1)
			var ang := lerpf(PI * 0.95, PI * 0.05, q)
			# media luna que se acerca al centro desde arriba (s = 1) o desde abajo (s = -1)
			pts.append(c + rgt * cos(ang) * 0.8 + up * s * (sin(ang) * 0.32 + 0.15 + close * 0.7))
			w.append(0.62 * fade * (0.4 + 0.6 * sin(q * PI)))
			u.append(q)
		cin.trazar(pts, w, u, Color(1, 0.5 + 0.3 * fade, 0.2, fade), fwd)
		core.trazar(pts, w.map(func(x): return x * 0.35), u, Color(1, 0.95, 0.8, fade), fwd)
	cin.queue_free()
	core.queue_free()

## Aura ígnea: anillo de fuego en el suelo, llamas que suben alrededor y luz que late.
func aura(a: Actor, dur := 1.3) -> void:
	var piv := Node3D.new()
	add_child(piv)
	piv.position = pies(a)
	var fl := trail(piv, {"tex": "fx_llama", "frames": 8, "n": 36, "life": 0.55, "ring": 0.75, "dir": Vector3.UP, "spread": 12.0, "v": Vector2(1.5, 2.6), "g": Vector3(0, 1.0, 0), "s": Vector2(0.35, 0.6), "grad": grad(FUEGO)})
	var em := trail(piv, {"tex": "fx_glow", "n": 20, "life": 1.0, "ring": 0.6, "dir": Vector3.UP, "spread": 25.0, "v": Vector2(1.0, 2.5), "s": Vector2(0.05, 0.1), "grad": grad([Color(1, 0.9, 0.5, 1), Color(1, 0.4, 0.1, 0)])})
	onda(pies(a), Color(1, 0.55, 0.2, 1), 0.2, 1.6, 0.5)
	var ring := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	qm.orientation = PlaneMesh.FACE_Y
	ring.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = mundo.tex3("fx_anillo")
	m.albedo_color = Color(1, 0.5, 0.15, 0.75)
	Efectos3D.vivo(m)
	ring.material_override = m
	ring.position = Vector3(0, 0.05, 0)
	piv.add_child(ring)
	var l := _luz_nueva()
	l.light_color = Color(1, 0.55, 0.2)
	l.omni_range = 4.0
	l.position = Vector3(0, 0.9, 0.4)
	piv.add_child(l)
	var g := _bill("fx_glow", Color(1, 0.5, 0.2, 0.32), 1.6)
	g.position = Vector3(0, 0.75, 0.4)
	piv.add_child(g)
	var t := 0.0
	while t < dur:
		t += await _frame()
		piv.position = pies(a)
		var pulse := 0.5 + 0.5 * sin(t * 14.0)
		l.light_energy = 1.8 + pulse * 1.2
		ring.scale = Vector3.ONE * (0.75 + 0.06 * pulse)
		ring.rotation.y = t * 2.0
		g.scale = Vector3.ONE * (1.4 + 0.3 * pulse)
		m.albedo_color.a = 0.75 * clampf((dur - t) / 0.3, 0.0, 1.0)
	fl.emitting = false
	em.emitting = false
	l.visible = false
	ring.visible = false
	g.visible = false
	get_tree().create_timer(1.0).timeout.connect(piv.queue_free)

# ---------------------------------------------------------------- precalentado
## El celular arma cada tipo de material la primera vez que se dibuja, y eso da un tirón.
## Aquí se dibuja una vez cada combinación usada, casi transparente, delante de la cámara.
func precalentar() -> void:
	var cb := mundo.cam3.global_transform.basis
	var p := mundo.cam3.global_position - cb.z * 12.0
	var nada := grad([Color(1, 1, 1, 0.004), Color(1, 1, 1, 0.0)])
	for o in [{"tex": "fx_glow"}, {"tex": "fx_chispa"}, {"tex": "fx_impacto"}, {"tex": "fx_llama", "frames": 8},
			{"tex": "fx_humo", "add": false}, {"tex": "fx_gota", "add": false}, {"tex": "fx_glow", "ring": 0.5}]:
		var q: Dictionary = o.duplicate()
		q.merge({"n": 2, "life": 0.5, "v": Vector2(0, 0.1), "s": Vector2(0.2, 0.2), "grad": nada})
		burst(p, q)
	for t in ["fx_glow", "fx_anillo"]:
		glow(p, Color(1, 1, 1, 0.004), 0.3, 0.5, 1.0, t)
	var b := _bill("fx_burbuja", Color(1, 1, 1, 0.004), 0.3, false, false)
	b.position = p
	add_child(b)
	onda(p, Color(1, 1, 1, 0.004), 0.2, 0.3, 0.5)
	var cins := [_cinta("fx_tajo"), _cinta("fx_agua")]
	for c in cins:
		c.trazar([p, p + cb.x * 0.3], [0.1, 0.1], [0.0, 1.0], Color(1, 1, 1, 0.004), -cb.z)
	luz(p, Color.WHITE, 0.03, 1.0, 0.5)
	await get_tree().create_timer(0.6).timeout
	b.queue_free()
	for c in cins:
		c.queue_free()

# ---------------------------------------------------------------- cola de Ignito
const TAIL := {"lado": Vector2(-22, -50), "izq": Vector2(22, -50), "frente": Vector2(9, -48), "espalda": Vector2(4, -42)}

func cola(a: Actor) -> void:
	var piv := Node3D.new()
	add_child(piv)
	var p := trail(piv, {"tex": "fx_llama", "frames": 8, "n": 10, "life": 0.32, "r": 0.03, "v": Vector2(0.1, 0.4), "g": Vector3(0, 2.0, 0), "s": Vector2(0.12, 0.2), "grad": grad([Color(1, 0.7, 0.3, 0.75), Color(1, 0.4, 0.12, 0.6), Color(0.6, 0.12, 0.05, 0)])})
	colas.append({"a": a, "piv": piv, "p": p})

func _process(_dt: float) -> void:
	for c in colas:
		var a: Actor = c.a
		var on := not a.faded and a.appear >= 1.0 and a.action != "caer" and a.is_inside_tree()
		c.p.emitting = on
		if on:
			var tp: Vector2 = TAIL.get(a.view, Vector2(0, -50)) * a.px_scale
			c.piv.position = mundo.to3(a.position + a.slide + Vector2(tp.x, 0), -tp.y + a.hop) + hacia_cam() * 0.1
