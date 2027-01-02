class_name Mundo3D
extends Node3D
## Villa Musgo en 3D real, al estilo HD-2D: casas con volumen y texturas de pixel art, bosque en
## capas que sube por una colina, montañas al fondo, sol de tarde con sombras reales y faroles con
## luz cálida. Personajes, ánimas, árboles y faroles son dibujos de pixel art parados en el mundo.
## 1 unidad = 1 casilla. Un punto del juego en 2D (x, y en píxeles; casilla de 32×20) cae en (x/32, 0, y/20).

const T := Vector2(32, 20)
const HILL := 9.0          # pendiente de la colina del norte
const PITCH_JUEGO := 38.68   # inclinación con la que el dibujo 2D y el 3D coinciden (sen = 20/32)

var sol: DirectionalLight3D
var L: Dictionary
var W := 30.0
var Hh := 24.0
var meta: Dictionary
var cam3: Camera3D
var pitch := PITCH_JUEGO
var dist := 22.5
var lift := 0.0     # sube el punto que mira la cámara (para la toma inicial del horizonte)
var target := Vector3.ZERO
var actores: Array = []      # {a: Actor, piv: Node3D, quad: MeshInstance3D, mat: ShaderMaterial, blob: MeshInstance3D}
var sprite_sh: Shader
var _tex := {}
var _mats := {}
var rng := RandomNumberGenerator.new()

# ---------------------------------------------------------------- carga
func tex3(name: String) -> Texture2D:
	if not _tex.has(name):
		# se usa la textura importada (también existe en la versión web) y se le agregan mipmaps
		var img: Image = (load("res://arte/tex3d/%s.png" % name) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		_tex[name] = ImageTexture.create_from_image(img)
	return _tex[name]

## Materiales de las casas: mismos colores y texturas, pero con el círculo para ver a través cuando
## la casa tapa a tu personaje (shaders/casa.gdshader), como en el juego original.
var _en_casa := false
var _casa_sh: Shader = preload("res://shaders/casa.gdshader")
func _mat_casa(k: String, t: Texture2D, c: Color, cut: bool, emit: float) -> ShaderMaterial:
	k = "casa_" + k
	if not _mats.has(k):
		var m := ShaderMaterial.new()
		m.shader = _casa_sh
		m.set_shader_parameter("usa_tex", t != null)
		if t:
			m.set_shader_parameter("tex", t)
		m.set_shader_parameter("color", c)
		m.set_shader_parameter("cut", cut)
		m.set_shader_parameter("emit", emit)
		_mats[k] = m
	return _mats[k]

func mat(name: String, cut := false) -> Material:
	var k := name + ("_c" if cut else "")
	if _en_casa:
		return _mat_casa(k, tex3(name), Color.WHITE, cut, 0.0)
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex3(name)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.roughness = 1.0
		m.metallic_specular = 0.1
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if cut:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
		_mats[k] = m
	return _mats[k]

func color_mat(c: Color, emit := 0.0) -> Material:
	var k := "col_" + c.to_html() + str(emit)
	if _en_casa:
		return _mat_casa(k, null, c, false, emit)
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 1.0
		m.metallic_specular = 0.1
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if emit > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = emit
		_mats[k] = m
	return _mats[k]

func sprite_mat(t: Texture2D, tint := Color.WHITE, flip := false) -> ShaderMaterial:
	var k := "spr_%d_%s_%s" % [t.get_instance_id(), tint.to_html(), flip]
	if not _mats.has(k):
		var m := ShaderMaterial.new()
		m.shader = sprite_sh
		m.set_shader_parameter("tex", t)
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("flip", flip)
		m.set_shader_parameter("decor", true)
		_mats[k] = m
	return _mats[k]

# ---------------------------------------------------------------- mallas
class Malla:
	var st := {}   # material -> SurfaceTool

	func _st(m: Material) -> SurfaceTool:
		if not st.has(m):
			var s := SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			st[m] = s
		return st[m]

	func tri(m: Material, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, n: Vector3) -> void:
		# Godot toma como cara de frente la que gira en sentido horario vista desde afuera
		if (b - a).cross(c - a).dot(n) > 0.0:
			var t := b; b = c; c = t
			var tu := ub; ub = uc; uc = tu
		var s := _st(m)
		s.set_normal(n); s.set_uv(ua); s.add_vertex(a)
		s.set_normal(n); s.set_uv(ub); s.add_vertex(b)
		s.set_normal(n); s.set_uv(uc); s.add_vertex(c)

	# p0 abajo-izq, p1 abajo-der, p2 arriba-der, p3 arriba-izq; uv en unidades de la textura
	func quad(m: Material, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, uv0: Vector2, uv2: Vector2, n := Vector3.ZERO) -> void:
		if n == Vector3.ZERO:
			n = (p1 - p0).cross(p3 - p0).normalized()
		var u0 := Vector2(uv0.x, uv0.y)
		var u1 := Vector2(uv2.x, uv0.y)
		var u2 := Vector2(uv2.x, uv2.y)
		var u3 := Vector2(uv0.x, uv2.y)
		tri(m, p0, p1, p2, u0, u1, u2, n)
		tri(m, p0, p2, p3, u0, u2, u3, n)

	# caja con textura pegada al mundo (tile = unidades que cubre la textura a lo ancho y alto)
	func box(m: Material, a: Vector3, b: Vector3, tile := Vector2(2, 2), bottom := false) -> void:
		var x0 := a.x; var x1 := b.x; var y0 := a.y; var y1 := b.y; var z0 := a.z; var z1 := b.z
		var tu := tile.x; var tv := tile.y
		quad(m, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector2(x0 / tu, -y0 / tv), Vector2(x1 / tu, -y1 / tv), Vector3(0, 0, 1))
		quad(m, Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector2(-x1 / tu, -y0 / tv), Vector2(-x0 / tu, -y1 / tv), Vector3(0, 0, -1))
		quad(m, Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector2(z0 / tu, -y0 / tv), Vector2(z1 / tu, -y1 / tv), Vector3(-1, 0, 0))
		quad(m, Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector2(-z1 / tu, -y0 / tv), Vector2(-z0 / tu, -y1 / tv), Vector3(1, 0, 0))
		quad(m, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector2(x0 / tu, z1 / tv), Vector2(x1 / tu, z0 / tv), Vector3(0, 1, 0))
		if bottom:
			quad(m, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector2(x0 / tu, z0 / tv), Vector2(x1 / tu, z1 / tv), Vector3(0, -1, 0))

	# lámina vertical mirando a la cámara (+z), con su textura entera
	func plate(m: Material, c: Vector3, w: float, h: float) -> void:
		quad(m, c + Vector3(-w / 2, 0, 0), c + Vector3(w / 2, 0, 0), c + Vector3(w / 2, h, 0), c + Vector3(-w / 2, h, 0), Vector2(0, 1), Vector2(1, 0), Vector3(0, 0, 1))

	func build(parent: Node3D, shadows := true) -> MeshInstance3D:
		var mesh := ArrayMesh.new()
		for m in st:
			var s: SurfaceTool = st[m]
			s.commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, m)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		return mi

# ---------------------------------------------------------------- armado
func build(lay: Dictionary, props_meta: Dictionary) -> void:
	L = lay
	W = float(L.w)
	Hh = float(L.h)
	meta = props_meta
	rng.seed = 17
	sprite_sh = load("res://shaders/sprite3d.gdshader")
	var interior: bool = L.get("interior", false)
	var cueva: bool = L.get("cueva", false) or L.get("cerrado", false)   # cerrado: grieta de volcán (sin bosque alrededor)
	_preparar_alturas()
	_ambiente(interior, cueva)
	_suelo()
	_agua()
	var m := Malla.new()
	for b in L.buildings:
		_en_casa = true
		if terrazas():   # cada casa sobre la altura de su terraza
			var antes := get_child_count()
			var mc := Malla.new()
			_casa(mc, b)
			var a := alt(float(b.x) + float(b.get("door", 2)) + 0.5, float(b.y) + float(b.h) - 0.5)
			var nodos: Array = []
			for i in range(antes, get_child_count()):
				nodos.append(get_child(i))
			mc.build(self).position.y = a
			for nd in nodos:
				(nd as Node3D).position.y += a
		else:
			_casa(m, b)
		_en_casa = false
	if interior:
		_paredes(m)
		_muebles(m)
		_cerrar_cbox()
	_bloques(m)
	m.build(self)
	lotear = true
	_deco()
	if not interior and not cueva:
		_matitas()
		_luciernagas()
	if not interior and not cueva:
		_bosque()
	_cerrar_lotes()
	if not interior and not cueva:
		_fondo()
	cam3 = Camera3D.new()
	cam3.fov = 26.0
	cam3.near = 0.5
	cam3.far = 160.0
	add_child(cam3)
	cam3.make_current()

func _ambiente(interior := false, cueva := false) -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#7fb2e2") if not interior else Color("#1c1a22")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#9fb0d8")      # sombras frías, azuladas
	e.ambient_light_energy = 0.56
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color("#bcd2ea")
	e.fog_density = 0.85
	e.fog_depth_begin = 26.0
	e.fog_depth_end = 75.0
	e.fog_depth_curve = 1.2
	if interior:   # bajo techo: luz cálida, sin niebla, fondo oscuro
		e.fog_enabled = false
		e.background_color = Color("#0b090e")
		e.ambient_light_color = Color("#ecdcc0")
		e.ambient_light_energy = 0.68
	if cueva:      # cueva: fondo negro, luz fría y tenue
		e.background_color = Color("#0c0a10")
		e.fog_light_color = Color("#0c0a10")
		e.fog_depth_begin = 14.0
		e.fog_depth_end = 40.0
		e.ambient_light_color = Color("#a8aed0")
		e.ambient_light_energy = 0.95
		if L.get("cerrado", false):   # grieta de volcán: luz cálida, rojiza
			e.background_color = Color("#1a0c08")
			e.fog_light_color = Color("#1a0c08")
			e.ambient_light_color = Color("#e0b098")
	we.environment = e
	add_child(we)
	env = e
	_base = {"bg": e.background_color, "amb": e.ambient_light_color, "ae": e.ambient_light_energy, "fog": e.fog_light_color}
	var sun := DirectionalLight3D.new()
	sol = sun
	sun.light_color = Color("#ffe2bc")             # sol de tarde, cálido
	sun.light_energy = 0.95 * (0.7 if cueva else 1.0) * (1.0 - float(L.get("oscuro", 0.0)))
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 48.0
	sun.transform = Transform3D(Basis.looking_at(Vector3(0.5, -0.76, -0.42).normalized(), Vector3.UP), Vector3.ZERO)
	add_child(sun)
	_base["sol"] = sun.light_energy
	_base["solc"] = sun.light_color

# ---------------------------------------------------------------- hora del día y clima
var env: Environment
var _base := {}
var _halos: Array = []    # [material, alfa de día, alfa de noche]
var oscuridad := 0.0
## a: oscuridad 0-0,72 (Reloj.luz), tinte: color del amanecer/atardecer, w: clima. Solo afuera.
func hora(a: float, tinte: Color, w: String) -> void:
	if env == null or L.get("interior", false) or L.get("cueva", false) or L.get("cerrado", false):
		return
	oscuridad = a
	var k := a / 0.72                       # 0 de día, 1 de noche cerrada
	var nub := 0.0
	if w in ["nublado", "niebla"]:
		nub = 0.35
	elif w == "lluvia":
		nub = 0.5
	elif w == "tormenta":
		nub = 0.7
	var noche_c := Color("#1a2450")
	env.background_color = _base.bg.lerp(Color("#5a6478"), nub * 0.8).lerp(Color("#0a1028"), k)
	env.fog_light_color = _base.fog.lerp(Color("#8a94a4"), nub * 0.8).lerp(noche_c, k)
	env.ambient_light_color = _base.amb.lerp(Color("#7a8ad0"), k)   # de noche, azul claro: sin faroles no se veía nada
	# de noche sube la luz ambiente (azul): el suelo y los personajes se ven igual, pero muros, casas y
	# árboles dependen del sol y de noche quedaban negros
	env.ambient_light_energy = _base.ae * (1.0 + 0.7 * k) * (1.0 - 0.08 * nub)
	if w == "niebla":
		env.fog_light_color = Color("#9aa6ae").lerp(noche_c, k)
		env.fog_density = 0.55
		env.fog_depth_begin = 12.0
		env.fog_depth_end = 48.0
	var pm: ShaderMaterial = get_parent().post_mat if get_parent() and "post_mat" in get_parent() else null
	if pm:   # sin rayos de sol de noche ni con el cielo cubierto
		pm.set_shader_parameter("rays", (1.0 - k) * (1.0 - minf(1.0, nub * 1.6)))
	sol.light_energy = _base.sol * (1.0 - 0.7 * k) * (1.0 - 0.45 * nub)
	var sc: Color = _base.solc
	if tinte.a > 0.0:
		sc = sc.lerp(Color(tinte.r, tinte.g, tinte.b), minf(1.0, tinte.a * 2.2))
	sol.light_color = sc.lerp(Color("#8ea0e0"), k)
	sol.shadow_opacity = 1.0 - 0.6 * maxf(k, nub)
	if agua_mat:
		agua_mat.set_shader_parameter("noche", k)
	if _luci_mat:   # luciérnagas: de noche y sin lluvia
		_luci_mat.set_shader_parameter("noche", clampf((k - 0.45) * 2.5, 0.0, 1.0) * (0.0 if w in ["lluvia", "tormenta"] else 1.0))
	for h in _halos:   # los faroles se encienden al caer la tarde
		var mt: StandardMaterial3D = h[0]
		mt.albedo_color.a = lerpf(h[1], h[2], k)

## luciérnagas sobre el pasto y las flores (se ven de noche; una sola llamada de dibujo)
var _luci_mat: ShaderMaterial
func _luciernagas() -> void:
	var pts: Array = []
	var rr := RandomNumberGenerator.new()
	rr.seed = 31
	for y in L.rows.size():
		var row := String(L.rows[y])
		for x in row.length():
			if row[x] in [",", "f"] and rr.randf() < 0.12 or row[x] == "." and rr.randf() < 0.025:
				pts.append(Vector3(x + rr.randf(), rr.randf_range(0.35, 1.1), y + rr.randf()))
	if pts.is_empty():
		return
	pts.shuffle()
	pts.resize(mini(pts.size(), 70))
	var qm := QuadMesh.new()
	qm.size = Vector2(0.6, 0.6)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = qm
	mm.instance_count = pts.size()
	for i in pts.size():
		mm.set_instance_transform(i, Transform3D(Basis(), pts[i]))
		mm.set_instance_custom_data(i, Color(rr.randf(), rr.randf_range(0.0, 1.2), 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	_luci_mat = ShaderMaterial.new()
	_luci_mat.shader = load("res://shaders/luciernaga.gdshader")
	_luci_mat.set_shader_parameter("tex", tex3("brillo"))
	mi.material_override = _luci_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(W + 4, 4, Hh + 4))
	add_child(mi)

func _plano(texname: String, c: Vector3, size: Vector2, uv_scale: Vector2, shadows := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	var m: StandardMaterial3D = mat(texname).duplicate()
	m.albedo_color = Color(0.86, 0.88, 0.86)
	m.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1)
	mi.material_override = m
	mi.position = c
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _suelo() -> void:
	var piso := _plano(L.get("suelo", "suelo_villa"), Vector3(W / 2.0, 0, Hh / 2.0), Vector2(W, Hh), Vector2.ONE)
	if L.get("cueva", false) or L.get("cerrado", false):
		(piso.material_override as StandardMaterial3D).albedo_color = Color(0.95, 0.95, 0.95)
		var roca := _plano("piedra", Vector3(W / 2.0, -0.03, Hh / 2.0), Vector2(W + 50, Hh + 50), Vector2((W + 50) / 2.0, (Hh + 50) / 2.0))
		(roca.material_override as StandardMaterial3D).albedo_color = Color(0.2, 0.17, 0.2)
		return
	if L.get("interior", false):
		(piso.material_override as StandardMaterial3D).albedo_color = Color(0.95, 0.95, 0.95)
		# afuera de la sala: piso de madera oscura (el vestíbulo), para que nunca se vea el vacío
		# afuera de la sala: oscuridad pareja (antes, tablas rojizas que se veían como un vacío raro)
		var fuera := _plano("madera", Vector3(W / 2.0, -0.03, Hh / 2.0 + 6.0), Vector2(W + 40, Hh + 40), Vector2.ONE)
		var fm := fuera.material_override as StandardMaterial3D
		fm.albedo_texture = null
		fm.albedo_color = Color("#0b090e")
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		return
	_suelo_vivo(piso, L.get("suelo", "suelo_villa"), Vector2.ONE)
	if terrazas():
		var tope := piso.material_override
		piso.queue_free()
		_suelo_terrazas(tope)
		return
	# pasto de afuera (alrededor del mapa, bajo el bosque)
	var afuera := _plano("pasto_grande", Vector3(W / 2.0, -0.02, Hh / 2.0 + 2.0), Vector2(W + 60, Hh + 20), Vector2((W + 60) / 8.0, (Hh + 20) / 8.0))
	_suelo_vivo(afuera, "pasto_grande", Vector2((W + 60) / 8.0, (Hh + 20) / 8.0))
	if not _es_villa():
		return
	# la colina del norte: sube detrás del pueblo
	var hill := _plano("pasto_bosque", Vector3(15, 0, -14), Vector2(90, 30), Vector2(45, 15))
	hill.rotation.x = deg_to_rad(HILL)
	hill.position = Vector3(15, 15.0 * sin(deg_to_rad(HILL)) - 0.05, -1.0 - 15.0 * cos(deg_to_rad(HILL)))

var _ruido_suelo: NoiseTexture2D = null
func _suelo_vivo(mi: MeshInstance3D, texname: String, esc: Vector2) -> void:
	if _ruido_suelo == null:
		var fn := FastNoiseLite.new()
		fn.seed = 7
		fn.frequency = 0.02
		fn.fractal_octaves = 3
		_ruido_suelo = NoiseTexture2D.new()
		_ruido_suelo.width = 256
		_ruido_suelo.height = 256
		_ruido_suelo.seamless = true
		_ruido_suelo.generate_mipmaps = true
		_ruido_suelo.noise = fn
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/suelo.gdshader")
	m.set_shader_parameter("tex", tex3(texname))
	m.set_shader_parameter("ruido", _ruido_suelo)
	m.set_shader_parameter("escala", esc)
	mi.material_override = m

## Agua («~» en el mapa): una capa animada encima del suelo dibujado (antes quedaba quieta)
var agua_mat: ShaderMaterial = null
func _agua() -> void:
	var m := Malla.new()
	var n := 0
	for y in L.rows.size():
		var row := String(L.rows[y])
		for x in row.length():
			if row[x] == "~":
				agua_mat = agua_mat if agua_mat else ShaderMaterial.new()
				var ya := alt(x + 0.5, y + 0.5) + 0.012
				m.quad(agua_mat, Vector3(x, ya, y + 1), Vector3(x + 1, ya, y + 1), Vector3(x + 1, ya, y), Vector3(x, ya, y), Vector2(0, 0), Vector2(1, 1), Vector3.UP)
				n += 1
	if n == 0:
		return
	agua_mat.shader = load("res://shaders/agua.gdshader")
	var mi := m.build(self, false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _es_villa() -> bool:
	return L.get("id", "villa") in ["villa", "villa_musgo"]

## muros de cueva, acantilados, bordillos y muebles (datos/mapas/*.json: [x0, z0, x1, z1, y0, y1, textura, tinte])
func _bloques(m: Malla) -> void:
	var inter: bool = L.get("interior", false)
	for b in L.get("bloques", []):
		if inter:   # los muebles se arman pieza por pieza (_muebles); aquí solo quedan muros
			var tx := int(floor((float(b[0]) + float(b[2])) * 0.5))
			var tz := int(floor((float(b[1]) + float(b[3])) * 0.5))
			var fr := _fila(tz)
			if tx >= 0 and tx < fr.length() and fr[tx] in MUEBLES:
				continue
		var tbx := int(floor((float(b[0]) + float(b[2])) * 0.5))
		var tbz := int(floor((float(b[1]) + float(b[3])) * 0.5))
		var fb := _fila(tbz)
		if not inter and tbx >= 0 and tbx < fb.length() and fb[tbx] == "=":
			if not terrazas():
				_escalon(m, float(b[0]), float(b[2]), float(tbz))
			continue
		var ab := alt((float(b[0]) + float(b[2])) * 0.5, float(b[3]) - 0.05)
		var mt: StandardMaterial3D = mat(b[6])
		var tint := Color(b[7])
		if tint != Color.WHITE:
			var k := "%s_%s" % [b[6], b[7]]
			if not _mats.has(k):
				_mats[k] = mat(b[6]).duplicate()
				_mats[k].albedo_color = tint
			mt = _mats[k]
		m.box(mt, Vector3(b[0], float(b[4]) + ab, b[1]), Vector3(b[2], float(b[5]) + ab, b[3]), Vector2(2, 2))

# ---------------------------------------------------------------- terrazas
## Desniveles del terreno: cada fila con bordillo («=») separa dos alturas. Al norte de la fila el
## suelo está ALT más alto; el bordillo es un borde de tierra del que se salta hacia abajo, y las
## casillas pisables de esa fila (el camino) son una subida que se camina en los dos sentidos.
## Antes el suelo era plano y el bordillo, una rampita suelta encima.
const ALT := 0.75
var _lineas: Array = []   # [fila, tipo por columna: 1 = subida (se camina), 0 = borde]
var _cam_alt := 0.0

func _preparar_alturas() -> void:
	_lineas.clear()
	_cam_alt = 0.0
	if L.get("interior", false) or L.get("cueva", false) or L.get("cerrado", false):
		return
	var libres: String = L.get("libres", ".:f")
	for y in L.rows.size():
		var r := String(L.rows[y])
		if r.count("=") < 3:
			continue
		var t := PackedByteArray()
		t.resize(r.length())
		for x in r.length():
			t[x] = 1 if (r[x] != "=" and libres.contains(r[x])) else 0
		_lineas.append([float(y), t])

func terrazas() -> bool:
	return not _lineas.is_empty()

## altura del suelo (en unidades 3D) en la casilla (x, z)
func alt(x: float, z: float) -> float:
	if _lineas.is_empty():
		return 0.0
	var xi := int(floor(x))
	var h := 0.0
	for l in _lineas:
		var f: float = l[0]
		var t: PackedByteArray = l[1]
		if xi >= 0 and xi < t.size() and t[xi] == 1:
			h += clampf((f + 1.75 - z) / 2.0, 0.0, 1.0)   # la subida: de f+1.75 (abajo) a f-0.25 (arriba)
		elif z < f + 0.75:
			h += 1.0
	return h * ALT

func _mats_terraza() -> void:
	if _mats.has("terraza_tierra"):
		return
	var tm: StandardMaterial3D = mat("acantilado").duplicate()
	tm.albedo_color = Color(0.92, 0.92, 0.9)
	_mats["terraza_tierra"] = tm
	var bm: StandardMaterial3D = mat("pasto").duplicate()
	bm.albedo_color = Color("#5e9440")
	_mats["terraza_borde"] = bm

## suelo del mapa en terrazas (celdas de 1/4 de casilla), con los frentes de tierra y un labio de
## pasto en cada borde; y alrededor, el pasto de afuera a la misma altura (bajo el bosque)
func _suelo_terrazas(tope: Material) -> void:
	_mats_terraza()
	var tierra: Material = _mats["terraza_tierra"]
	var borde: Material = _mats["terraza_borde"]
	var m := Malla.new()
	_terreno(m, tope, tierra, borde, 0.0, 0.0, W, Hh, 4, true, 0.0)
	m.build(self, true)   # los bordes echan su sombra sobre el pasto de abajo
	# afuera: anillo de celdas de una casilla, con el pasto grande
	var tmp := MeshInstance3D.new()
	_suelo_vivo(tmp, "pasto_grande", Vector2.ONE)
	var mat_f: Material = tmp.material_override
	tmp.free()
	var fuera := Malla.new()
	for caja in [[-30.0, -14.0, W + 30.0, 0.0], [-30.0, Hh, W + 30.0, Hh + 12.0], [-30.0, 0.0, 0.0, Hh], [W, 0.0, W + 30.0, Hh]]:
		_terreno(fuera, mat_f, tierra, borde, caja[0], caja[1], caja[2], caja[3], 1, false, -0.02)
	var fi := fuera.build(self, false)
	fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## una zona rectangular del terreno: cara de arriba (uv del mapa o del mundo) y frentes donde cambia la altura
func _terreno(m: Malla, tope: Material, tierra: Material, borde: Material, ax: float, az: float, bx: float, bz: float, n: int, uv_mapa: bool, dy: float) -> void:
	var s := 1.0 / n
	var nx := int(round((bx - ax) * n))
	var nz := int(round((bz - az) * n))
	var h0 := PackedFloat32Array()
	var h1 := PackedFloat32Array()
	h0.resize(nx * nz)
	h1.resize(nx * nz)
	for j in nz:
		var z0 := az + j * s
		for i in nx:
			var xc := ax + (i + 0.5) * s
			h0[j * nx + i] = alt(xc, z0 + 0.001) + dy
			h1[j * nx + i] = alt(xc, z0 + s - 0.001) + dy
	# caras de arriba: tramos de celdas seguidas con la misma altura, en una sola pieza
	for j in nz:
		var z0 := az + j * s
		var z1 := z0 + s
		var i := 0
		while i < nx:
			var k := j * nx + i
			var i1 := i + 1
			while i1 < nx and absf(h0[j * nx + i1] - h0[k]) < 0.001 and absf(h1[j * nx + i1] - h1[k]) < 0.001:
				i1 += 1
			var x0 := ax + i * s
			var x1 := ax + i1 * s
			var u0 := Vector2(x0 / W, z1 / Hh) if uv_mapa else Vector2(x0 / 8.0, z1 / 8.0)
			var u2 := Vector2(x1 / W, z0 / Hh) if uv_mapa else Vector2(x1 / 8.0, z0 / 8.0)
			m.quad(tope, Vector3(x0, h1[k], z1), Vector3(x1, h1[k], z1), Vector3(x1, h0[k], z0), Vector3(x0, h0[k], z0), u0, u2)
			i = i1
	# frentes: entre una fila de celdas y la siguiente
	for j in nz - 1:
		var z := az + (j + 1) * s
		var i := 0
		while i < nx:
			var a := h1[j * nx + i]
			var b := h0[(j + 1) * nx + i]
			if absf(a - b) < 0.005:
				i += 1
				continue
			var i1 := i + 1
			while i1 < nx and absf(h1[j * nx + i1] - a) < 0.001 and absf(h0[(j + 1) * nx + i1] - b) < 0.001:
				i1 += 1
			var x0 := ax + i * s
			var x1 := ax + i1 * s
			var hi := maxf(a, b)
			var lo := minf(a, b)
			var nrm := Vector3(0, 0, 1) if a > b else Vector3(0, 0, -1)
			m.quad(tierra, Vector3(x0, lo, z), Vector3(x1, lo, z), Vector3(x1, hi - 0.04, z), Vector3(x0, hi - 0.04, z), Vector2(x0 / 2.0, -lo / ALT), Vector2(x1 / 2.0, -(hi - 0.04) / ALT), nrm)
			if a > b:   # labio de pasto que asoma sobre el frente de tierra
				m.quad(borde, Vector3(x0, hi - 0.07, z + 0.05), Vector3(x1, hi - 0.07, z + 0.05), Vector3(x1, hi + 0.004, z - 0.08), Vector3(x0, hi + 0.004, z - 0.08), Vector2(x0 / 2.0, 0.0), Vector2(x1 / 2.0, 0.1), Vector3(0, 0.6, 1).normalized())
			i = i1
	# costados (los bordes de la subida): entre una columna de celdas y la siguiente
	for i in nx - 1:
		var x := ax + (i + 1) * s
		for j in nz:
			var k := j * nx + i
			var l0 := h0[k]
			var l1 := h1[k]
			var r0 := h0[k + 1]
			var r1 := h1[k + 1]
			if absf(l0 - r0) < 0.005 and absf(l1 - r1) < 0.005:
				continue
			var z0 := az + j * s
			var z1 := z0 + s
			var nrm := Vector3(1, 0, 0) if l0 + l1 > r0 + r1 else Vector3(-1, 0, 0)
			m.tri(tierra, Vector3(x, l0, z0), Vector3(x, l1, z1), Vector3(x, r1, z1), Vector2(z0 / 2.0, -l0 / ALT), Vector2(z1 / 2.0, -l1 / ALT), Vector2(z1 / 2.0, -r1 / ALT), nrm)
			m.tri(tierra, Vector3(x, l0, z0), Vector3(x, r1, z1), Vector3(x, r0, z0), Vector2(z0 / 2.0, -l0 / ALT), Vector2(z1 / 2.0, -r1 / ALT), Vector2(z0 / 2.0, -r0 / ALT), nrm)

## Escalón de tierra («=»): un borde de pasto un poco alzado con el frente de tierra, como un
## relieve del terreno (se baja saltando, no se sube). Antes era una tirita de piedra que parecía muro.
func _escalon(m: Malla, x0: float, x1: float, fila: float) -> void:
	if not _mats.has("escalon_tierra"):
		var tm: StandardMaterial3D = mat("piedra").duplicate()
		tm.albedo_color = Color("#9a7448")
		_mats["escalon_tierra"] = tm
		var gm: StandardMaterial3D = mat("pasto").duplicate()
		gm.albedo_color = Color("#d8f0b0")
		_mats["escalon_pasto"] = gm
		var bm: StandardMaterial3D = mat("pasto").duplicate()
		bm.albedo_color = Color("#6a9a48")
		_mats["escalon_borde"] = bm
	var tierra: Material = _mats["escalon_tierra"]
	var pasto: Material = _mats["escalon_pasto"]
	var borde: Material = _mats["escalon_borde"]
	var h := 0.34
	var za := fila - 0.35   # donde empieza a subir, desde el pasto de arriba
	var zb := fila + 0.25   # la cima
	var zf := fila + 0.88   # el frente
	# rampa suave por detrás (de pasto) y la cima plana
	m.quad(pasto, Vector3(x0, 0.0, za), Vector3(x1, 0.0, za), Vector3(x1, h, zb), Vector3(x0, h, zb), Vector2(x0 / 2.0, za / 2.0), Vector2(x1 / 2.0, zb / 2.0))
	m.quad(pasto, Vector3(x0, h, zb), Vector3(x1, h, zb), Vector3(x1, h, zf - 0.08), Vector3(x0, h, zf - 0.08), Vector2(x0 / 2.0, zb / 2.0), Vector2(x1 / 2.0, zf / 2.0), Vector3(0, 1, 0))
	# el labio de pasto más oscuro que asoma sobre el frente
	m.quad(borde, Vector3(x0, h, zf - 0.08), Vector3(x1, h, zf - 0.08), Vector3(x1, h - 0.06, zf + 0.02), Vector3(x0, h - 0.06, zf + 0.02), Vector2(x0 / 2.0, 0.0), Vector2(x1 / 2.0, 0.1))
	# frente de tierra, un poco inclinado hacia atrás
	m.quad(tierra, Vector3(x0, 0.0, zf + 0.06), Vector3(x1, 0.0, zf + 0.06), Vector3(x1, h - 0.06, zf + 0.02), Vector3(x0, h - 0.06, zf + 0.02), Vector2(x0 / 1.5, 0.0), Vector2(x1 / 1.5, (h - 0.06) / 1.5), Vector3(0, 0.25, 1).normalized())
	# costados
	for x in [x0, x1]:
		var n := Vector3(-1 if x == x0 else 1, 0, 0)
		m.tri(tierra, Vector3(x, 0.0, za), Vector3(x, h, zb), Vector3(x, 0.0, zb), Vector2(za, 0), Vector2(zb, h), Vector2(zb, 0), n)
		m.quad(tierra, Vector3(x, 0.0, zb), Vector3(x, 0.0, zf + 0.06), Vector3(x, h, zf), Vector3(x, h, zb), Vector2(zb, 0), Vector2(zf, h), n)

# ---------------------------------------------------------------- interiores
## Rediseño de los interiores: paredes con papel pintado, zócalo de madera y molduras; muebles
## armados pieza por pieza según el plano (estantes con libros, mesas con patas, camas, tele, PC,
## mostradores, máquina curadora); ventanas con cortinas y haces de luz; cuadros en la pared.
## Antes: cajas de tablas iguales para todo, paredes encima de la primera columna de la sala
## y un vacío rojizo alrededor.
const MUEBLES := "bnapevhkY"
const PALETA := {
	"casa": {"pared": "#e9d9b4", "raya": "#d8c294", "motivo": 0, "zocalo": "#8a5a36", "moldura": "#5e3d26", "acento": "#b8543c"},
	"lab": {"pared": "#e6eef0", "raya": "#cdd9dd", "motivo": 1, "zocalo": "#7f93a3", "moldura": "#52606e", "acento": "#4f8fbf"},
	"centro": {"pared": "#f7e4e8", "raya": "#ecc8d0", "motivo": 2, "zocalo": "#c65a76", "moldura": "#8e3550", "acento": "#e06c8c"},
	"tienda": {"pared": "#e0eedb", "raya": "#c6dcc0", "motivo": 0, "zocalo": "#3f7a58", "moldura": "#27513a", "acento": "#3f8ac0"},
	"gym": {"pared": "#b8ab96", "raya": "#9a8c76", "motivo": 3, "zocalo": "#6a5640", "moldura": "#43362a", "acento": "#c8a040"},
}
const LIBROS := ["#b8433a", "#3f6fa8", "#d8a23a", "#4f8a4a", "#7a4f8e", "#e8dcc0", "#2f4f5f"]

## piezas de un solo color de los interiores: todas en una malla con color por vértice (antes
## cada color era un material aparte y una llamada de dibujo más)
var _stc: SurfaceTool = null
var _stb: SurfaceTool = null   # las que brillan (pantallas, luces): sin sombreado
func _cbox(a: Vector3, b: Vector3, c: Color, brilla := false) -> void:
	if brilla:
		if _stb == null:
			_stb = SurfaceTool.new()
			_stb.begin(Mesh.PRIMITIVE_TRIANGLES)
	elif _stc == null:
		_stc = SurfaceTool.new()
		_stc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st := _stb if brilla else _stc
	var x0 := minf(a.x, b.x); var x1 := maxf(a.x, b.x)
	var y0 := minf(a.y, b.y); var y1 := maxf(a.y, b.y)
	var z0 := minf(a.z, b.z); var z1 := maxf(a.z, b.z)
	var caras := [
		[Vector3(0, 0, 1), [Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1)]],
		[Vector3(0, 0, -1), [Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0)]],
		[Vector3(1, 0, 0), [Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1)]],
		[Vector3(-1, 0, 0), [Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0)]],
		[Vector3(0, 1, 0), [Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0)]],
	]
	for cara in caras:
		var n: Vector3 = cara[0]
		var q: Array = cara[1]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_color(c)
			st.set_normal(n)
			st.add_vertex(q[idx])

func _cerrar_cbox() -> void:
	for k in 2:
		var st := _stc if k == 0 else _stb
		if st == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var mt := StandardMaterial3D.new()
		mt.vertex_color_use_as_albedo = true
		mt.vertex_color_is_srgb = true   # los colores vienen en hex (sRGB); sin esto salían más oscuros
		mt.roughness = 1.0
		mt.metallic_specular = 0.1
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		if k == 1:
			mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = mt
		add_child(mi)
	_stc = null
	_stb = null

func _tipo_interior() -> String:
	var id := String(L.get("id", ""))
	if id.begins_with("gym"):
		return "gym"
	for t in ["centro", "tienda", "lab"]:
		if id.begins_with(t):
			return t
	return "casa"

func _fila(y: int) -> String:
	return String(L.rows[y]) if y >= 0 and y < L.rows.size() else ""

func _tex_pared(p: Dictionary) -> ImageTexture:
	var base := Color(p.pared)
	var raya := Color(p.raya)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var rr := RandomNumberGenerator.new()
	rr.seed = 5
	for y in 32:
		for x in 32:
			var c := base
			match int(p.motivo):
				0:   # rayas verticales finas con florcitas
					if x % 8 == 0:
						c = raya
					elif x % 8 == 4 and y % 8 == 3:
						c = Color(p.acento).lerp(base, 0.55)
					elif x % 8 == 4 and (y % 8 == 2 or y % 8 == 4):
						c = raya
				1:   # paneles lisos con junta
					if y % 16 == 0 or x % 16 == 0:
						c = raya
					elif y % 16 == 1 or x % 16 == 1:
						c = base.lightened(0.06)
				2:   # rombos suaves
					if (x + y) % 16 == 0 or (x - y + 32) % 16 == 0:
						c = raya
				3:   # sillares de piedra
					var fila := y / 8
					var dx := 8 if fila % 2 == 1 else 0
					if y % 8 == 0 or (x + dx) % 16 == 0:
						c = raya.darkened(0.15)
			if rr.randf() < 0.08:
				c = c.darkened(0.035)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _mat_tex(k: String, t: Texture2D, tint := Color.WHITE) -> StandardMaterial3D:
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_texture = t
		m.albedo_color = tint
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.roughness = 1.0
		m.metallic_specular = 0.1
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[k] = m
	return _mats[k]

func _paredes(m: Malla) -> void:
	var tipo := _tipo_interior()
	var p: Dictionary = PALETA[tipo]
	var gym := _fila(0).contains("Z")
	var alto := 2.7 if gym else 2.5
	var lado := 2.0 if gym else 1.75    # los muros de los lados, más bajos: no tapan a nadie
	var pared := _mat_tex("pared_" + tipo, _tex_pared(p))
	var zoc := _mat_tex("zocalo_" + tipo, tex3("madera"), Color(p.zocalo).lerp(Color.WHITE, 0.5))
	var mold: Color = Color(p.moldura)
	var tapa: Color = Color("#241b1e")
	var x0 := 1.0 if gym else 0.0          # caras de adentro
	var x1 := W - 1.0 if gym else W
	var xa := x0 - (1.2 if gym else 0.35)  # caras de afuera
	var xb := x1 + (1.2 if gym else 0.35)
	# fondo (la fila 0 del plano es el muro)
	m.box(pared, Vector3(xa, 0, -0.25), Vector3(xb, alto, 1.0), Vector2(1, 1))
	m.box(zoc, Vector3(x0, 0, 1.0), Vector3(x1, 0.78, 1.05), Vector2(2, 2))
	_cbox(Vector3(x0, 0.78, 1.0), Vector3(x1, 0.86, 1.09), mold)
	_cbox(Vector3(x0, alto - 0.12, 1.0), Vector3(x1, alto, 1.1), mold)
	_cbox(Vector3(xa, alto, -0.25), Vector3(xb, alto + 0.05, 1.1), tapa)
	# lados
	for s in [[xa, x0, x0, x0 + 0.05], [x1, xb, x1 - 0.05, x1]]:
		m.box(pared, Vector3(s[0], 0, 1.0), Vector3(s[1], lado, Hh + 0.3), Vector2(1, 1))
		m.box(zoc, Vector3(s[2], 0, 1.0), Vector3(s[3], 0.78, Hh + 0.3), Vector2(2, 2))
		_cbox(Vector3(s[0], lado, 1.0), Vector3(s[1], lado + 0.05, Hh + 0.3), tapa)
	# frente: muro bajo con la puerta abierta
	var dx := int(W / 2.0)
	for sl in L.get("salidas", []):
		if sl.has("tile") and int(sl.tile[1]) >= int(Hh) - 1:
			dx = int(sl.tile[0])
			break
	for s in [[xa, float(dx)], [float(dx + 1), xb]]:
		if s[1] > s[0]:
			m.box(pared, Vector3(s[0], 0, Hh - 0.1), Vector3(s[1], 0.5, Hh + 0.3), Vector2(1, 1))
			_cbox(Vector3(s[0], 0.5, Hh - 0.1), Vector3(s[1], 0.55, Hh + 0.3), tapa)
	for px in [float(dx) - 0.08, float(dx + 1) - 0.04]:   # marco de la puerta
		_cbox(Vector3(px, 0, Hh - 0.12), Vector3(px + 0.12, 0.62, Hh + 0.32), mold)
	# ventanas («X» en la fila 0): marco, alféizar, cortinas y un haz de luz que entra
	var vm := mat("ventana", true)
	var cort: Color = Color(p.acento)
	var cort2: Color = Color(p.acento).darkened(0.25)
	var f0 := _fila(0)
	for x in f0.length():
		if f0[x] != "X":
			continue
		var cx: float = x + 0.5
		m.quad(vm, Vector3(cx - 0.4, 1.05, 1.06), Vector3(cx + 0.4, 1.05, 1.06), Vector3(cx + 0.4, 2.05, 1.06), Vector3(cx - 0.4, 2.05, 1.06), Vector2(0, 1), Vector2(1, 0), Vector3(0, 0, 1))
		_cbox(Vector3(cx - 0.5, 0.97, 1.0), Vector3(cx + 0.5, 1.05, 1.18), mold)
		_cbox(Vector3(cx - 0.46, 2.05, 1.0), Vector3(cx + 0.46, 2.11, 1.1), mold)
		_cbox(Vector3(cx - 0.62, 0.9, 1.08), Vector3(cx - 0.4, 2.2, 1.14), cort)
		_cbox(Vector3(cx + 0.4, 0.9, 1.08), Vector3(cx + 0.62, 2.2, 1.14), cort)
		_cbox(Vector3(cx - 0.66, 2.12, 1.08), Vector3(cx + 0.66, 2.3, 1.16), cort2)
		_haz(cx)
	_cuadros(m, tipo, p)
	# luz de lámparas del techo: manchas cálidas en el piso
	if Hh < 10.0:
		_luz(Vector3(W / 2.0, 2.4, Hh * 0.55), 1.0, 5.5, false)
	else:
		for z in [Hh * 0.35, Hh * 0.72]:
			_luz(Vector3(W / 2.0, 2.4, z), 1.0, 6.0, false)

## haz de luz de una ventana: una franja inclinada que baja hasta el piso, sumada (sin sombras)
var _haz_mat: StandardMaterial3D = null
func _haz(cx: float) -> void:
	if _haz_mat == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.5))
		g.set_color(1, Color(1, 1, 1, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
		gt.width = 4
		gt.height = 64
		_haz_mat = StandardMaterial3D.new()
		_haz_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_haz_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_haz_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_haz_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_haz_mat.albedo_texture = gt
		_haz_mat.albedo_color = Color(1.0, 0.86, 0.6, 0.32)
		_haz_mat.no_depth_test = false
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := [Vector3(cx - 0.38, 2.0, 1.1), Vector3(cx + 0.38, 2.0, 1.1), Vector3(cx + 0.78, 0.02, 3.3), Vector3(cx - 0.02, 0.02, 3.3)]
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uv[i])
		st.add_vertex(a[i])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _haz_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# la mancha de sol en el piso
	var pool := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(1.0, 0.9)
	pq.orientation = PlaneMesh.FACE_Y
	pool.mesh = pq
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.albedo_color = Color(1.0, 0.85, 0.55, 0.16)
	pool.material_override = pm
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.position = Vector3(cx + 0.38, 0.025, 3.0)
	add_child(pool)

## cuadros y carteles en la pared del fondo, donde no hay ventana ni mueble alto delante
func _cuadros(m: Malla, tipo: String, p: Dictionary) -> void:
	var f0 := _fila(0)
	var f1 := _fila(1)
	var marco: Color = Color(p.moldura).darkened(0.2)
	if tipo == "gym":   # estandartes con el color de la medalla del gimnasio
		var gc := {"gym1": "#4f9a4a", "gym2": "#a07a4a", "gym3": "#3f7ac0", "gym4": "#d0583a", "gym5": "#6ab8a0", "gym6": "#b060c0"}
		var c := Color(gc.get(String(L.get("id", "")), p.acento))
		for fx in [0.25, 0.5, 0.75]:
			var cx: float = W * fx
			_cbox(Vector3(cx - 0.42, 2.2, 1.0), Vector3(cx + 0.42, 2.28, 1.12), marco)
			_cbox(Vector3(cx - 0.36, 1.0, 1.0), Vector3(cx + 0.36, 2.2, 1.08), c)
			_cbox(Vector3(cx - 0.36, 1.0, 1.08), Vector3(cx + 0.36, 1.08, 1.09), c.darkened(0.3))
			_cbox(Vector3(cx - 0.15, 1.45, 1.08), Vector3(cx + 0.15, 1.8, 1.09), Color("#f4ecd8"))
			_cbox(Vector3(cx - 0.08, 1.53, 1.09), Vector3(cx + 0.08, 1.72, 1.1), c.lightened(0.2))
		return
	var usados: Array = []
	for x in range(1, f0.length() - 1):
		if f0[x] != "x" or f0[x - 1] == "X" or f0[x + 1] == "X":
			continue
		if x < f1.length() and f1[x] in "bkYh":
			continue
		var lejos := true
		for u in usados:
			if absi(u - x) < 3:
				lejos = false
		if not lejos:
			continue
		usados.append(x)
		var cx: float = x + 0.5
		var k := usados.size() - 1
		if tipo == "lab" and k % 2 == 0:   # pizarra con fórmulas
			_cbox(Vector3(cx - 0.62, 1.15, 1.0), Vector3(cx + 0.62, 2.0, 1.06), marco)
			_cbox(Vector3(cx - 0.55, 1.22, 1.06), Vector3(cx + 0.55, 1.93, 1.08), Color("#2f4a3c"))
			for i in 3:
				_cbox(Vector3(cx - 0.42, 1.78 - i * 0.18, 1.08), Vector3(cx - 0.42 + 0.3 + 0.2 * ((i + x) % 3), 1.8 - i * 0.18, 1.09), Color("#dfe8e0"))
		elif tipo == "centro" and k == 0:   # emblema del centro: cruz blanca en círculo rosa
			_cbox(Vector3(cx - 0.4, 1.3, 1.0), Vector3(cx + 0.4, 2.1, 1.06), Color(p.acento))
			_cbox(Vector3(cx - 0.08, 1.45, 1.06), Vector3(cx + 0.08, 1.95, 1.08), Color.WHITE)
			_cbox(Vector3(cx - 0.25, 1.62, 1.06), Vector3(cx + 0.25, 1.78, 1.08), Color.WHITE)
		elif tipo == "casa" and k == 1:   # reloj de pared
			_cbox(Vector3(cx - 0.2, 1.55, 1.0), Vector3(cx + 0.2, 1.95, 1.06), marco)
			_cbox(Vector3(cx - 0.15, 1.6, 1.06), Vector3(cx + 0.15, 1.9, 1.07), Color("#f4ecd8"))
			_cbox(Vector3(cx - 0.015, 1.74, 1.07), Vector3(cx + 0.015, 1.86, 1.08), marco)
			_cbox(Vector3(cx - 0.015, 1.74, 1.07), Vector3(cx + 0.09, 1.765, 1.08), marco)
		else:   # cuadro: paisaje pintado (cielo, cerro, sol)
			_cbox(Vector3(cx - 0.42, 1.25, 1.0), Vector3(cx + 0.42, 1.9, 1.06), marco)
			var cielo := Color("#8ec4e8") if (x + k) % 2 == 0 else Color("#f0b890")
			_cbox(Vector3(cx - 0.35, 1.32, 1.06), Vector3(cx + 0.35, 1.83, 1.07), cielo)
			_cbox(Vector3(cx - 0.35, 1.32, 1.07), Vector3(cx + 0.35, 1.5, 1.075), Color("#5f9a52"))
			_cbox(Vector3(cx - 0.1, 1.32, 1.075), Vector3(cx + 0.35, 1.58, 1.08), Color("#4a7e46"))
			_cbox(Vector3(cx - 0.24, 1.64, 1.07), Vector3(cx - 0.14, 1.74, 1.08), Color("#fff0b0"))
		if tipo == "tienda" and k == 0:   # letrero de la tienda sobre el cuadro
			_cbox(Vector3(cx - 0.7, 2.05, 1.0), Vector3(cx + 0.7, 2.32, 1.08), Color(p.acento))

## muebles del plano, pieza por pieza
func _muebles(m: Malla) -> void:
	var tipo := _tipo_interior()
	var p: Dictionary = PALETA[tipo]
	var madera := _mat_tex("mueble_madera", tex3("madera"), Color("#c0aa94"))
	var oscura := _mat_tex("mueble_oscura", tex3("madera"), Color("#8a7260"))
	var clara := _mat_tex("mueble_clara", tex3("madera_clara"), Color.WHITE)
	var blanco: Color = Color("#f2eee6")
	var negro: Color = Color("#2a2630")
	var rr := RandomNumberGenerator.new()
	rr.seed = 11
	var hechas := {}
	for y in L.rows.size():
		var row := _fila(y)
		for x in row.length():
			var c: String = row[x]
			if not c in MUEBLES or hechas.has(Vector2i(x, y)):
				continue
			match c:
				"b":   # estante con libros
					var x0: float = x + 0.04
					var x1: float = x + 0.96
					var z0: float = y + 0.04
					var z1: float = y + 0.62
					var h := 1.85
					m.box(oscura, Vector3(x0, 0, z0), Vector3(x1, h, z0 + 0.06), Vector2(2, 2))
					m.box(madera, Vector3(x0, 0, z0), Vector3(x0 + 0.07, h, z1), Vector2(2, 2))
					m.box(madera, Vector3(x1 - 0.07, 0, z0), Vector3(x1, h, z1), Vector2(2, 2))
					m.box(madera, Vector3(x0 - 0.02, h, z0), Vector3(x1 + 0.02, h + 0.06, z1 + 0.03), Vector2(2, 2))
					for i in 4:
						var yb := 0.08 + i * 0.44
						m.box(madera, Vector3(x0, yb - 0.04, z0), Vector3(x1, yb, z1), Vector2(2, 2))
						var bx := x0 + 0.09
						if tipo == "tienda":   # productos: frascos, cajas y bolsas, no libros
							while bx < x1 - 0.2:
								var w2 := rr.randf_range(0.12, 0.2)
								var bh2 := rr.randf_range(0.14, 0.3)
								var pc: Color = [Color("#e8603a"), Color("#4fa8d8"), Color("#f0d060"), Color("#7ac05a"), Color("#e87aa0"), Color("#f4eee0")][rr.randi() % 6]
								_cbox(Vector3(bx, yb, z0 + 0.15), Vector3(bx + w2 - 0.03, yb + bh2, z1 - 0.06), pc)
								_cbox(Vector3(bx + 0.02, yb + bh2 * 0.4, z1 - 0.061), Vector3(bx + w2 - 0.05, yb + bh2 * 0.7, z1 - 0.055), Color("#f8f4ec"))
								bx += w2
							continue
						while bx < x1 - 0.14:
							var w := rr.randf_range(0.06, 0.12)
							var bh := rr.randf_range(0.24, 0.36)
							var col := color_mat(Color(LIBROS[rr.randi() % LIBROS.size()]))
							if rr.randf() < 0.12:   # uno inclinado o un hueco
								bx += w
								continue
							m.box(col, Vector3(bx, yb, z0 + 0.12), Vector3(bx + w - 0.01, yb + bh, z1 - 0.04))
							bx += w
				"a", "n":   # mesa o mostrador: junta las casillas vecinas iguales
					var xe: int = x
					while xe + 1 < row.length() and row[xe + 1] == c:
						xe += 1
					var ye: int = y
					while ye + 1 < L.rows.size() and _fila(ye + 1).length() > x and _fila(ye + 1)[x] == c:
						ye += 1
					for yy in range(y, ye + 1):
						for xx in range(x, xe + 1):
							hechas[Vector2i(xx, yy)] = true
					var a0: Vector3 = Vector3(x + 0.08, 0, y + 0.12)
					var a1: Vector3 = Vector3(xe + 0.92, 0, ye + 0.88)
					if c == "a":
						var ht := 0.72
						m.box(clara, Vector3(a0.x - 0.04, ht - 0.07, a0.z - 0.04), Vector3(a1.x + 0.04, ht, a1.z + 0.04), Vector2(2, 2))
						for lx in [a0.x + 0.04, a1.x - 0.12]:
							for lz in [a0.z + 0.04, a1.z - 0.12]:
								m.box(madera, Vector3(lx, 0, lz), Vector3(lx + 0.08, ht - 0.07, lz + 0.08))
						# mantel al medio y un florero
						var mc: Vector3 = (a0 + a1) * 0.5
						_cbox(Vector3(mc.x - 0.35, ht, a0.z + 0.05), Vector3(mc.x + 0.35, ht + 0.01, a1.z - 0.05), Color(p.acento).lightened(0.35))
						_cbox(Vector3(mc.x - 0.07, ht + 0.01, mc.z - 0.07), Vector3(mc.x + 0.07, ht + 0.2, mc.z + 0.07), Color("#e8e0d0"))
						_cbox(Vector3(mc.x - 0.1, ht + 0.2, mc.z - 0.06), Vector3(mc.x + 0.02, ht + 0.3, mc.z + 0.04), Color("#e85a70"))
						_cbox(Vector3(mc.x - 0.0, ht + 0.22, mc.z - 0.02), Vector3(mc.x + 0.1, ht + 0.31, mc.z + 0.08), Color("#f0c848"))
					else:
						var hm := 0.95
						var frente := Color(p.zocalo)
						_cbox(Vector3(a0.x, 0, a0.z), Vector3(a1.x, hm - 0.08, a1.z), frente)
						_cbox(Vector3(a0.x, 0.35, a0.z - 0.005), Vector3(a1.x, 0.45, a1.z + 0.005), frente.lightened(0.35))
						m.box(clara, Vector3(a0.x - 0.06, hm - 0.08, a0.z - 0.06), Vector3(a1.x + 0.06, hm, a1.z + 0.06), Vector2(2, 2))
						if tipo == "tienda":   # caja registradora
							_cbox(Vector3(a0.x + 0.15, hm, a0.z + 0.15), Vector3(a0.x + 0.55, hm + 0.22, a0.z + 0.5), negro)
							_cbox(Vector3(a0.x + 0.2, hm + 0.22, a0.z + 0.2), Vector3(a0.x + 0.5, hm + 0.3, a0.z + 0.24), Color("#8fe0a0"), true)
						elif tipo == "centro":   # campanita y libro de visitas
							_cbox(Vector3(a1.x - 0.4, hm, a0.z + 0.3), Vector3(a1.x - 0.3, hm + 0.1, a0.z + 0.4), Color("#f0c848"))
							_cbox(Vector3(a0.x + 0.3, hm, a0.z + 0.25), Vector3(a0.x + 0.65, hm + 0.04, a0.z + 0.5), Color("#3f6fa8"))
				"e":   # cama
					var z0: float = y + 0.02
					m.box(oscura, Vector3(x + 0.05, 0, z0), Vector3(x + 0.95, 0.85, z0 + 0.1), Vector2(2, 2))
					m.box(madera, Vector3(x + 0.06, 0, z0 + 0.1), Vector3(x + 0.94, 0.3, y + 1.15), Vector2(2, 2))
					_cbox(Vector3(x + 0.1, 0.3, z0 + 0.1), Vector3(x + 0.9, 0.44, y + 1.1), blanco)
					_cbox(Vector3(x + 0.2, 0.44, z0 + 0.14), Vector3(x + 0.8, 0.54, z0 + 0.38), Color("#fffaf0"))
					_cbox(Vector3(x + 0.08, 0.3, z0 + 0.45), Vector3(x + 0.92, 0.48, y + 1.12), Color(p.acento))
					_cbox(Vector3(x + 0.08, 0.48, z0 + 0.45), Vector3(x + 0.92, 0.49, z0 + 0.55), Color(p.acento).lightened(0.3))
				"v":   # tele sobre un mueble bajo
					m.box(madera, Vector3(x + 0.08, 0, y + 0.2), Vector3(x + 0.92, 0.42, y + 0.7), Vector2(2, 2))
					_cbox(Vector3(x + 0.14, 0.42, y + 0.26), Vector3(x + 0.86, 0.95, y + 0.5), negro)
					_cbox(Vector3(x + 0.19, 0.47, y + 0.5), Vector3(x + 0.81, 0.9, y + 0.51), Color("#6ab8e8"), true)
				"p":   # escritorio con computador
					m.box(madera, Vector3(x + 0.06, 0.62, y + 0.15), Vector3(x + 0.94, 0.7, y + 0.8), Vector2(2, 2))
					m.box(oscura, Vector3(x + 0.08, 0, y + 0.18), Vector3(x + 0.3, 0.62, y + 0.78), Vector2(2, 2))
					m.box(oscura, Vector3(x + 0.8, 0, y + 0.18), Vector3(x + 0.92, 0.62, y + 0.78), Vector2(2, 2))
					_cbox(Vector3(x + 0.2, 0.7, y + 0.22), Vector3(x + 0.8, 1.18, y + 0.34), Color("#d8d8e0"))
					_cbox(Vector3(x + 0.25, 0.75, y + 0.34), Vector3(x + 0.75, 1.13, y + 0.345), Color("#58b8f0"), true)
					_cbox(Vector3(x + 0.28, 0.7, y + 0.45), Vector3(x + 0.72, 0.72, y + 0.6), Color("#c8c8d0"))
				"h":   # máquina curadora: base, bandeja con esferas que brillan
					_cbox(Vector3(x + 0.05, 0, y + 0.1), Vector3(x + 0.95, 0.9, y + 0.85), blanco)
					_cbox(Vector3(x + 0.05, 0.3, y + 0.09), Vector3(x + 0.95, 0.4, y + 0.86), Color(p.acento))
					_cbox(Vector3(x + 0.12, 0.9, y + 0.15), Vector3(x + 0.88, 1.0, y + 0.8), Color("#d0c8d8"))
					for i in 6:
						var ex: float = x + 0.22 + (i % 3) * 0.24
						var ez: float = y + 0.3 + (i / 3) * 0.26
						_cbox(Vector3(ex - 0.06, 1.0, ez - 0.06), Vector3(ex + 0.06, 1.1, ez + 0.06), Color("#ff6a7a") if i % 2 == 0 else Color("#fff4f0"), true)
					_cbox(Vector3(x + 0.2, 1.0, y + 0.1), Vector3(x + 0.8, 1.45, y + 0.18), Color("#2a2630"))
					_cbox(Vector3(x + 0.26, 1.06, y + 0.18), Vector3(x + 0.74, 1.39, y + 0.185), Color("#7af0c0"), true)
				"Y":   # tablón de misiones: corcho con papelitos
					m.box(oscura, Vector3(x + 0.1, 0, y + 0.5), Vector3(x + 0.18, 1.55, y + 0.58))
					m.box(oscura, Vector3(x + 0.82, 0, y + 0.5), Vector3(x + 0.9, 1.55, y + 0.58))
					m.box(madera, Vector3(x + 0.04, 0.7, y + 0.46), Vector3(x + 0.96, 1.6, y + 0.52), Vector2(2, 2))
					_cbox(Vector3(x + 0.1, 0.76, y + 0.52), Vector3(x + 0.9, 1.54, y + 0.53), Color("#c29564"))
					for i in 5:
						var nx: float = x + 0.16 + (i % 3) * 0.24 + rr.randf_range(-0.03, 0.03)
						var ny := 0.86 + (i / 3) * 0.32 + rr.randf_range(-0.03, 0.05)
						var nc: Color = [Color("#fff8e0"), Color("#fff0a0"), Color("#d8f0ff")][i % 3]
						_cbox(Vector3(nx, ny, y + 0.53), Vector3(nx + 0.17, ny + 0.22, y + 0.54), nc)
						_cbox(Vector3(nx + 0.07, ny + 0.18, y + 0.54), Vector3(nx + 0.1, ny + 0.21, y + 0.555), Color("#d04040"))
				"k":   # máquina del laboratorio
					_cbox(Vector3(x + 0.06, 0, y + 0.1), Vector3(x + 0.94, 1.4, y + 0.75), Color("#9aa4b0"))
					_cbox(Vector3(x + 0.06, 1.4, y + 0.1), Vector3(x + 0.94, 1.46, y + 0.78), Color("#6a7480"))
					_cbox(Vector3(x + 0.18, 0.75, y + 0.75), Vector3(x + 0.82, 1.25, y + 0.76), negro)
					_cbox(Vector3(x + 0.22, 0.79, y + 0.76), Vector3(x + 0.78, 1.21, y + 0.765), Color("#80f0a0"), true)
					for i in 3:
						var bc: Color = [Color("#ff5a5a"), Color("#f0c848"), Color("#5ab0ff")][i]
						_cbox(Vector3(x + 0.25 + i * 0.2, 0.5, y + 0.75), Vector3(x + 0.35 + i * 0.2, 0.6, y + 0.78), bc, true)

func _sprite(t: Texture2D, p: Vector3, anchor: Vector2, sx := 1.0, sy := 1.25, tint := Color.WHITE, flip := false, shadows := true) -> Node3D:
	var piv := Node3D.new()
	piv.position = p
	piv.scale = Vector3(sx, sy, sx)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	var sz := t.get_size()
	qm.size = sz / 32.0
	q.mesh = qm
	q.position = Vector3((sz.x / 2 - anchor.x) / 32.0, (anchor.y - sz.y / 2) / 32.0, 0)
	if flip:
		q.position.x = -q.position.x
	q.material_override = sprite_mat(t, tint, flip)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piv.add_child(q)
	add_child(piv)
	return piv

func prop_tex(k: String) -> Texture2D:
	return Arte.tex("res://arte/props/%s.png" % k)

func _prop(k: String, p: Vector3, s := 1.0, tint := Color.WHITE, flip := false, shadows := true) -> Node3D:
	var an: Array = meta[k].anchor
	if lotear:   # al armar el mapa: se juntan y se dibujan todos los iguales de una vez
		_lote(prop_tex(k), p, Vector2(an[0], an[1]), s, 1.25 * s, tint, flip, shadows)
		return null
	return _sprite(prop_tex(k), p, Vector2(an[0], an[1]), s, 1.25 * s, tint, flip, shadows)

# ---------------------------------------------------------------- dibujos en lote
## Cada árbol, arbusto o flor suelto era una pieza aparte que la tarjeta gráfica dibujaba por separado
## (en Villa Musgo, unas 700 por cuadro). Ahora los que usan el mismo dibujo van juntos en una sola.
var lotear := false
var _lotes := {}
func _lote(t: Texture2D, p: Vector3, anchor: Vector2, sx: float, sy: float, tint: Color, flip: bool, shadows: bool) -> void:
	var key := "%d_%s" % [t.get_instance_id(), shadows]
	if not _lotes.has(key):
		_lotes[key] = {"t": t, "an": anchor, "sh": shadows, "xf": [], "c": []}
	var sz := t.get_size()
	var off := Vector3((sz.x / 2 - anchor.x) / 32.0, (anchor.y - sz.y / 2) / 32.0, 0)
	if flip:
		off.x = -off.x
	_lotes[key].xf.append(Transform3D(Basis().scaled(Vector3(sx, sy, sx)), p) * Transform3D(Basis(), off))
	_lotes[key].c.append(Color(tint.r, tint.g, tint.b, 1.0 if flip else 0.0))

func _cerrar_lotes() -> void:
	var sh: Shader = load("res://shaders/sprite3d_lote.gdshader")
	for key in _lotes:
		var lt: Dictionary = _lotes[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		var qm := QuadMesh.new()
		qm.size = (lt.t as Texture2D).get_size() / 32.0
		mm.mesh = qm
		mm.instance_count = lt.xf.size()
		for i in lt.xf.size():
			mm.set_instance_transform(i, lt.xf[i])
			mm.set_instance_custom_data(i, lt.c[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("tex", lt.t)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lt.sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_lotes = {}
	lotear = false

func _luz(p: Vector3, energy := 1.3, rango := 3.6, halo := true) -> void:
	# Antes cada farol tenía una luz real; en el celular cada luz obliga a volver a pintar todo el suelo,
	# así que ahora la luz va pintada: una mancha cálida en el suelo que se suma a lo que hay debajo.
	var pool := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(rango * 0.9, rango * 0.9)
	pq.orientation = PlaneMesh.FACE_Y
	pool.mesh = pq
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.albedo_texture = tex3("brillo")
	pm.albedo_color = Color(1.0, 0.72, 0.42, 0.16 * energy)
	_halos.append([pm, 0.16 * energy, 0.5 * energy])
	pool.material_override = pm
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.position = Vector3(p.x, alt(p.x, p.z) + 0.03, p.z)
	add_child(pool)
	# halo que brilla (se suma a lo que hay detrás); bajo techo no: se veía como una mancha flotando
	if not halo:
		return
	var h := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.3, 1.3)
	h.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = tex3("brillo")
	m.albedo_color = Color(1.0, 0.78, 0.5, 0.85)
	_halos.append([m, 0.55, 1.0])
	m.no_depth_test = false
	h.material_override = m
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.position = p
	add_child(h)

## obstáculos que se quitan con una habilidad de campo (Cortar, Romper): casilla -> nodo
var quitables := {}

func _deco() -> void:
	var pm := Malla.new()
	for d in L.deco:
		var k: String = d.k
		var p := Vector3(d.x, alt(d.x, d.y), d.y)
		if d.has("quitar"):
			var piezas := Malla.new()
			if k == "roca":
				_roca(piezas, p, Color(d.get("tint", "#8a7e72")), float(d.get("s", 1.0)), d.get("grieta", false))
				quitables["%d,%d" % [d.tile[0], d.tile[1]]] = piezas.build(self)
			else:
				var saved := lotear
				lotear = false
				quitables["%d,%d" % [d.tile[0], d.tile[1]]] = _prop(k, p, float(d.get("s", 1.0)))
				lotear = saved
			continue
		match k:
			"roca":
				_roca(pm, p, Color(d.get("tint", "#8a7e72")), float(d.get("s", 1.0)), d.get("grieta", false))
				continue
			"barril":
				_barril(pm, mat("madera_clara"), p + Vector3(0, 0, -0.2))
				continue
			"buzon":
				pm.box(color_mat(Color("#5a4632")), p + Vector3(-0.05, 0, -0.05), p + Vector3(0.05, 0.75, 0.05))
				pm.box(color_mat(Color("#c84a3a")), p + Vector3(-0.2, 0.7, -0.15), p + Vector3(0.2, 1.0, 0.15))
				continue
			"estatua":
				pm.box(mat("piedra_clara"), p + Vector3(-0.38, 0, -0.38), p + Vector3(0.38, 0.35, 0.38), Vector2(1, 1))
				pm.box(mat("piedra_clara"), p + Vector3(-0.22, 0.35, -0.22), p + Vector3(0.22, 1.5, 0.22), Vector2(1, 2))
				continue
			"maceta":
				pm.box(color_mat(Color("#b8643a")), p + Vector3(-0.22, 0, -0.22), p + Vector3(0.22, 0.38, 0.22))
				_prop("arbusto", p + Vector3(0, 0.3, 0.05), 0.62)
				continue
			"grieta":
				_grieta(p, Color(d.color) if d.has("color") else Color(0.75, 0.45, 1.0, 0.95))
				continue
		if d.has("s"):   # tamaño fijo (interiores: macetas, plantas)
			_prop(k, p, float(d.s))
			continue
		if d.has("s"):   # tamaño fijo (interiores: macetas, plantas)
			_prop(k, p, float(d.s))
			continue
		if _es_villa() and (k.begins_with("arbol") or k.begins_with("pino")) and p.z > 21.8 and p.x > 2.5 and p.x < W - 2.5:
			if rng.randf() < 0.5:
				_prop("arbusto", p + Vector3(rng.randf_range(-0.3, 0.3), 0, 0.3), rng.randf_range(1.0, 1.4), Color(1, 1, 1).darkened(0.08), rng.randf() < 0.5)
			elif rng.randf() < 0.5:
				_prop(k, p + Vector3(0, 0, 0.6), rng.randf_range(0.55, 0.7), Color(1, 1, 1).darkened(0.1), rng.randf() < 0.5)
			continue
		if k.begins_with("arbol") or k.begins_with("pino"):
			_prop(k, p, rng.randf_range(0.95, 1.15), Color(1, 1, 1).darkened(rng.randf_range(0.0, 0.12)), rng.randf() < 0.5)
		else:
			_prop(k, p)
		if k == "farol":
			_luz(p + Vector3(0, (meta.farol.anchor[1] - 9) / 32.0 * 1.25, 0.15), 1.5, 4.0)

	_cerrar_deco(pm)

func _cerrar_deco(pm: Malla) -> void:
	pm.build(self)

## roca de pocos lados, con la textura de piedra (y una grieta clara si se puede romper)
func _roca(m: Malla, p: Vector3, tint: Color, s := 1.0, grieta := false) -> void:
	var k := "roca_" + tint.to_html()
	if not _mats.has(k):
		_mats[k] = mat("piedra").duplicate()
		_mats[k].albedo_color = tint
	var mt: StandardMaterial3D = _mats[k]
	var r := 0.42 * s
	var h := 0.62 * s
	var n := 7
	var semilla := int(p.x * 13.0 + p.z * 7.0)
	var top := p + Vector3(0.04, h, -0.02)
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var r0 := r * (0.85 + 0.3 * fmod(abs(sin(semilla + i * 1.7)), 1.0))
		var r1 := r * (0.85 + 0.3 * fmod(abs(sin(semilla + (i + 1) % n * 1.7)), 1.0))
		var b0 := p + Vector3(cos(a0) * r0, 0, sin(a0) * r0 * 0.8)
		var b1 := p + Vector3(cos(a1) * r1, 0, sin(a1) * r1 * 0.8)
		var m0 := p + Vector3(cos(a0) * r0 * 0.75, h * 0.6, sin(a0) * r0 * 0.6)
		var m1 := p + Vector3(cos(a1) * r1 * 0.75, h * 0.6, sin(a1) * r1 * 0.6)
		var nn := Vector3(cos((a0 + a1) / 2), 0.4, sin((a0 + a1) / 2)).normalized()
		m.quad(mt, b0, b1, m1, m0, Vector2(float(i) / n, 0.5), Vector2(float(i + 1) / n, 0), nn)
		m.tri(mt, m0, m1, top, Vector2(0, 0.5), Vector2(0.5, 0.5), Vector2(0.25, 0), (nn + Vector3.UP).normalized())
	if grieta:
		var gc := color_mat(Color("#f0e0b0"))
		m.box(gc, p + Vector3(-0.03, 0.08, r * 0.62), p + Vector3(0.03, h * 0.7, r * 0.7))
		m.box(gc, p + Vector3(-0.15, h * 0.35, r * 0.6), p + Vector3(0.03, h * 0.4, r * 0.68))

## Grieta Ánima: un portal que brilla en el aire
## puntos de recolección (bayas, minerales, hongos): lo que se recoge se esconde hasta que vuelve a crecer
var nodos_rec := {}   # "x,y" -> Node3D con lo recogible
func nodo_rec(x: int, y: int, k: String, listo: bool) -> void:
	var g := Node3D.new()
	g.position = Vector3(x + 0.5, alt(x + 0.5, y + 0.5), y + 0.5)
	add_child(g)
	var extra := Node3D.new()
	g.add_child(extra)
	var pm := Malla.new()
	var pe := Malla.new()
	match k:
		"baya":
			var antes := lotear
			lotear = false   # el mapa ya está armado: este arbusto va suelto
			_prop("arbusto", g.position, 0.8)
			lotear = antes
			for i in 9:
				var a := i * 2.4
				var e := 0.5 + (i % 3) * 0.35
				var q := Vector3(cos(a) * sin(e) * 0.36, 0.42 + cos(e) * 0.28, sin(a) * sin(e) * 0.36 + 0.12)
				pe.box(color_mat(Color("#e03050") if i % 3 else Color("#f070a0"), 0.25), q - Vector3(0.065, 0.065, 0.065), q + Vector3(0.065, 0.065, 0.065))
		"mineral":
			_roca(pm, Vector3.ZERO, Color("#7a7088"), 0.9)
			for c in [[-0.12, 0.0, 0.5], [0.08, -0.05, 0.62], [0.2, 0.1, 0.4]]:
				pe.box(color_mat(Color("#a0f0ff")), Vector3(c[0] - 0.05, 0.3, c[1] - 0.05), Vector3(c[0] + 0.05, 0.3 + c[2] * 0.6, c[1] + 0.05))
		_:
			for c in [[-0.18, 0.05, 1.0], [0.12, -0.1, 1.25], [0.22, 0.2, 0.8]]:
				var s: float = c[2]
				pe.box(color_mat(Color("#e8dcc0")), Vector3(c[0] - 0.04 * s, 0, c[1] - 0.04 * s), Vector3(c[0] + 0.04 * s, 0.2 * s, c[1] + 0.04 * s))
				pe.box(color_mat(Color("#b07040")), Vector3(c[0] - 0.14 * s, 0.18 * s, c[1] - 0.14 * s), Vector3(c[0] + 0.14 * s, 0.28 * s, c[1] + 0.14 * s))
	if not pm.st.is_empty():
		pm.build(g, true)
	if not pe.st.is_empty():
		pe.build(extra, true)
	extra.visible = listo
	nodos_rec["%d,%d" % [x, y]] = extra

func nodo_recogido(x: int, y: int) -> void:
	var e = nodos_rec.get("%d,%d" % [x, y])
	if e:
		e.visible = false

func _grieta(p: Vector3, col := Color(0.75, 0.45, 1.0, 0.95)) -> void:
	var b := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.5, 2.0)
	b.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.albedo_texture = tex3("fx_espiral")
	m.albedo_color = col
	b.material_override = m
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.position = p + Vector3(0, 1.05, 0)
	add_child(b)
	var tw := b.create_tween().set_loops()
	tw.tween_property(b, "rotation:z", TAU, 3.0).from(0.0)
	_luz(p + Vector3(0, 0.6, 0.2), 1.6, 3.5)

func _bosque() -> void:
	var kinds := ["arbol1", "arbol2", "arbol3", "arbol1", "pino1", "pino2", "pino1"]
	var pts: Array = []
	# colina del norte: capas de árboles que suben
	var villa := _es_villa()
	var z := -0.6
	while z > -15.0 and villa:
		var x := -16.0 + rng.randf() * 1.2
		while x < 46.0:
			pts.append(Vector3(x + rng.randf_range(-0.4, 0.4), 0, z + rng.randf_range(-0.3, 0.3)))
			x += rng.randf_range(1.2, 1.9)
		z -= rng.randf_range(1.0, 1.5)
	# salidas: casillas de camino en el borde del mapa (por ahí no se plantan árboles)
	var salidas: Array = []
	for y in int(Hh):
		var r: String = L.rows[y]
		for x in int(W):
			if r[x] == ":" and (x == 0 or x == int(W) - 1 or y == 0 or y == int(Hh) - 1):
				salidas.append(Vector2(x + 0.5, y + 0.5))
	var z0 := -0.5 if villa else -9.0
	# costados, arriba y abajo
	for i in (420 if villa else int(9.0 * (W + 32.0) * (Hh + 14.0) / 60.0)):
		var p := Vector3(rng.randf_range(-16, W + 16), 0, rng.randf_range(z0, Hh + 6.0))
		var inside: bool = p.x > -0.3 and p.x < W + 0.3 and p.z > -0.3 and p.z < Hh + 0.4
		if inside:
			continue
		var libre := false
		for s in salidas:
			var sv: Vector2 = s
			var horiz: bool = sv.x < 1.0 or sv.x > W - 1.0
			if horiz and absf(p.z - sv.y) < 1.4 and (p.x - W / 2.0) * (sv.x - W / 2.0) > 0.0:
				libre = true
			elif not horiz and absf(p.x - sv.x) < 1.6 and (p.z - Hh / 2.0) * (sv.y - Hh / 2.0) > 0.0:
				libre = true
		if libre:
			continue
		if villa and p.z > Hh - 2.5 and p.x > 1.0 and p.x < W - 1.0:
			continue
		if p.z > Hh + 4.5:
			continue
		pts.append(p)
	# flores y matas sueltas en el borde sur
	for i in (40 if villa else 0):
		var fp := Vector3(rng.randf_range(0, W), 0, rng.randf_range(Hh - 0.6, Hh + 4.5))
		fp.y = alt(fp.x, fp.z)
		if absf(fp.x - 15.0) < 1.4:
			continue
		_prop("flores" if rng.randf() < 0.6 else "arbusto", fp, rng.randf_range(0.8, 1.2), Color.WHITE, rng.randf() < 0.5, false)
	pts.sort_custom(func(a, b): return a.z < b.z)
	# sin árboles casi en el mismo lugar: se encimaban y sus dibujos peleaban por delante y detrás
	var quedan: Array = []
	for p in pts:
		var junto := false
		for i in range(quedan.size() - 1, -1, -1):
			var q: Vector3 = quedan[i]
			if p.z - q.z > 0.5:
				break
			if absf(p.x - q.x) < 0.85 and absf(p.z - q.z) < 0.5:
				junto = true
				break
		if not junto:
			quedan.append(p)
	pts = quedan
	for i in pts.size():   # cada uno a una profundidad distinta (nunca dos en el mismo plano)
		pts[i] = pts[i] + Vector3(0, 0, i * 0.0005)
	for p in pts:
		var y := alt(p.x, p.z)
		if p.z < -1.0 and villa:
			y = (-1.0 - p.z) * tan(deg_to_rad(HILL))
		var far := clampf(-p.z / 20.0, 0.0, 1.0)
		var tint := Color(1, 1, 1).darkened(rng.randf_range(0.02, 0.16) + far * 0.18)
		var k: String = kinds[rng.randi() % kinds.size()]
		_prop(k, Vector3(p.x, y, p.z), rng.randf_range(0.95, 1.3), tint, rng.randf() < 0.5, p.z > -7.0)

func _fondo() -> void:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(190, 59.4)
	mi.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex3("fondo")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.disable_fog = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(W / 2.0, 17, -46)
	add_child(mi)

# ---------------------------------------------------------------- casas
const ESTILO := {
	"centro": {"muro": "yeso", "techo": "tejas_rojo", "puerta": "puerta_doble", "ventana": "ventana", "toldo": "toldo_rojo", "borde": "#c8423a", "chimenea": false},
	"tienda": {"muro": "yeso", "techo": "tejas_azul", "puerta": "puerta_doble", "ventana": "ventana", "toldo": "toldo_azul", "borde": "#3462c0", "chimenea": false, "barriles": true},
	"casa_a": {"muro": "tablas_cafe", "techo": "tejas_cafe", "puerta": "puerta", "ventana": "ventana_verde", "porche": true, "borde": "#6a4428", "chimenea": true, "barriles": true},
	"casa_b": {"muro": "tablas_verde", "techo": "tejas_verde", "puerta": "puerta", "ventana": "ventana_roja", "borde": "#5a4a3a", "chimenea": true, "ventanas": 3},
	"gimnasio": {"muro": "tablas_gym", "techo": "tejas_gym", "puerta": "puerta_gym", "ventana": "ventana", "borde": "#6a5a44", "gym": true},
	"lab": {"muro": "yeso", "techo": "tejas_azul", "puerta": "puerta_doble", "ventana": "ventana", "borde": "#5a7aa0", "chimenea": false, "ventanas": 3},
	"forja": {"muro": "piedra", "techo": "tejas_rojo", "puerta": "puerta", "ventana": "ventana_roja", "borde": "#4a3a34", "chimenea": true, "barriles": true},
	"torre": {"muro": "tablas_gym", "techo": "tejas_azul", "puerta": "puerta_gym", "ventana": "ventana", "borde": "#2a2440", "gym": true},
}

func _casa(m: Malla, b: Dictionary) -> void:
	var e: Dictionary = ESTILO[b.sprite]
	var gym: bool = e.get("gym", false)
	var x0: float = b.x + 0.15
	var x1: float = b.x + b.w - 0.15
	var z1: float = b.y + b.h - 0.12
	var z0: float = b.y + 1.0
	var base := 0.5 if gym else 0.0
	var hw := 3.5 if gym else 2.75
	var hr := 2.3 if gym else 1.85
	var dx: float = b.x + b.door + 0.5
	var muro := mat(e.muro)
	var borde := color_mat(Color(e.borde))
	var piedra := mat("piedra")
	if gym:
		# base de piedra con escalones
		m.box(mat("piedra_clara"), Vector3(x0 - 0.45, 0, z0 - 0.3), Vector3(x1 + 0.45, base, z1 + 0.35), Vector2(2, 1))
		m.box(mat("piedra_clara"), Vector3(dx - 1.5, 0, z1 + 0.35), Vector3(dx + 1.5, base * 0.5, z1 + 0.75), Vector2(2, 1))
	else:
		m.box(piedra, Vector3(x0 - 0.06, 0, z0 - 0.06), Vector3(x1 + 0.06, 0.38, z1 + 0.06), Vector2(2, 1))
	var y0 := base + (0.0 if gym else 0.38)
	var yt := base + hw
	# muros (con las puntas triangulares a los costados)
	var zm := (z0 + z1) / 2.0
	m.box(muro, Vector3(x0, y0, z0), Vector3(x1, yt, z1))
	for sx in [x0, x1]:
		var n := Vector3(-1 if sx == x0 else 1, 0, 0)
		m.tri(muro, Vector3(sx, yt, z0), Vector3(sx, yt, z1), Vector3(sx, yt + hr, zm), Vector2(z0 / 2, -yt / 2), Vector2(z1 / 2, -yt / 2), Vector2(zm / 2, -(yt + hr) / 2), n)
	# esquineros y franja bajo el alero
	for cx in [x0, x1]:
		for cz in [z0, z1]:
			m.box(borde, Vector3(cx - 0.09, y0, cz - 0.09), Vector3(cx + 0.09, yt, cz + 0.09))
	m.box(borde, Vector3(x0 - 0.05, yt - 0.16, z1 - 0.02), Vector3(x1 + 0.05, yt, z1 + 0.07))
	# techo a dos aguas con alero
	var oz := 0.45
	var ox := 0.3
	var techo := mat(e.techo)
	var ye := yt - 0.28
	var slope := Vector2(z1 + oz - zm, hr + 0.28).length()
	var nf := Vector3(0, z1 + oz - zm, hr + 0.28).normalized()
	m.quad(techo, Vector3(x0 - ox, ye, z1 + oz), Vector3(x1 + ox, ye, z1 + oz), Vector3(x1 + ox, yt + hr, zm), Vector3(x0 - ox, yt + hr, zm), Vector2((x0 - ox) / 2, slope / 2), Vector2((x1 + ox) / 2, 0), nf)
	m.quad(techo, Vector3(x1 + ox, ye, z0 - oz), Vector3(x0 - ox, ye, z0 - oz), Vector3(x0 - ox, yt + hr, zm), Vector3(x1 + ox, yt + hr, zm), Vector2((x1 + ox) / 2, slope / 2), Vector2((x0 - ox) / 2, 0), Vector3(0, nf.y, -nf.z))
	# canto del techo (grosor) y cumbrera
	var canto := color_mat(Color(e.borde).darkened(0.25))
	m.box(canto, Vector3(x0 - ox, ye - 0.14, z1 + oz - 0.04), Vector3(x1 + ox, ye + 0.02, z1 + oz + 0.04))
	m.box(canto, Vector3(x0 - ox - 0.02, yt + hr - 0.06, zm - 0.12), Vector3(x1 + ox + 0.02, yt + hr + 0.12, zm + 0.12))
	for sx in [x0 - ox, x1 + ox]:
		var s := -1.0 if sx < x0 else 1.0
		m.box(canto, Vector3(sx - 0.04 * s, ye, z1 + oz - 0.05), Vector3(sx + 0.06 * s, ye + 0.12, z1 + oz + 0.05))
	if e.get("chimenea", false):
		var cx := x1 - 1.0
		m.box(piedra, Vector3(cx - 0.3, yt + hr * 0.35, zm - 1.0), Vector3(cx + 0.3, yt + hr + 0.7, zm - 0.4), Vector2(2, 1))
		m.box(canto, Vector3(cx - 0.36, yt + hr + 0.62, zm - 1.06), Vector3(cx + 0.36, yt + hr + 0.78, zm - 0.34))
	# puerta con escalón
	var pt := tex3(e.puerta)
	var pw := pt.get_width() / 32.0
	var ph := pt.get_height() / 32.0
	m.plate(mat(e.puerta), Vector3(dx, y0 - (0.04 if not gym else 0.0), z1 + 0.03), pw, ph)
	m.box(borde, Vector3(dx - pw / 2 - 0.1, y0, z1), Vector3(dx - pw / 2, y0 + ph + 0.1, z1 + 0.08))
	m.box(borde, Vector3(dx + pw / 2, y0, z1), Vector3(dx + pw / 2 + 0.1, y0 + ph + 0.1, z1 + 0.08))
	m.box(borde, Vector3(dx - pw / 2 - 0.1, y0 + ph, z1), Vector3(dx + pw / 2 + 0.1, y0 + ph + 0.12, z1 + 0.1))
	if not gym:
		m.box(mat("piedra_clara"), Vector3(dx - pw / 2 - 0.2, 0, z1), Vector3(dx + pw / 2 + 0.2, 0.16, z1 + 0.45), Vector2(2, 1))
	# ventanas repartidas a los lados de la puerta
	var vt := mat(e.ventana, true)
	var nv: int = e.get("ventanas", 2)
	var xs: Array = []
	if nv == 3:
		xs = [x0 + 0.95, x0 + 2.0, x1 - 0.95]
	else:
		xs = [x0 + 0.9 + (0.25 if gym else 0.0), x1 - 0.9 - (0.25 if gym else 0.0)]
	for wx0 in xs:
		var wx: float = wx0
		if absf(wx - dx) < pw / 2 + 0.7:
			wx = dx + signf(wx - dx + 0.01) * (pw / 2 + 0.75)
		if wx < x0 + 0.55 or wx > x1 - 0.55:
			continue
		var wy := y0 + 0.75
		m.plate(vt, Vector3(wx, wy, z1 + 0.04), 1.0, 1.19)
		if e.has("toldo"):
			_toldo(m, e.toldo, wx, wy + 1.32, z1, 1.25)
	if e.has("toldo"):
		_toldo(m, e.toldo, dx, y0 + ph + 0.5, z1, pw + 0.6)
	if e.get("porche", false):
		var pm := mat("madera")
		for px in [dx - 0.9, dx + 0.9]:
			m.box(pm, Vector3(px - 0.07, 0, z1 + 1.0), Vector3(px + 0.07, y0 + ph + 0.35, z1 + 1.14), Vector2(1, 2))
		m.quad(mat(e.techo), Vector3(dx - 1.15, y0 + ph + 0.3, z1 + 1.25), Vector3(dx + 1.15, y0 + ph + 0.3, z1 + 1.25), Vector3(dx + 1.15, y0 + ph + 0.85, z1), Vector3(dx - 1.15, y0 + ph + 0.85, z1), Vector2(0, 0.7), Vector2(1.15, 0))
		m.box(canto, Vector3(dx - 1.15, y0 + ph + 0.2, z1 + 1.18), Vector3(dx + 1.15, y0 + ph + 0.32, z1 + 1.28))
	if gym:
		# pórtico con columnas, losa y letrero
		var colm := color_mat(Color("#f2ece0"))
		for cx in [dx - 1.95, dx - 0.95, dx + 0.95, dx + 1.95]:
			m.box(colm, Vector3(cx - 0.16, base, z1 + 0.95), Vector3(cx + 0.16, yt - 0.05, z1 + 1.27))
			m.box(color_mat(Color("#d8d0c0")), Vector3(cx - 0.22, base, z1 + 0.89), Vector3(cx + 0.22, base + 0.18, z1 + 1.33))
		m.box(color_mat(Color("#3e7a3e")), Vector3(dx - 2.5, yt - 0.05, z1), Vector3(dx + 2.5, yt + 0.3, z1 + 1.45))
		m.box(colm, Vector3(dx - 2.55, yt + 0.3, z1), Vector3(dx + 2.55, yt + 0.42, z1 + 1.5))
		m.plate(mat("letrero_gym"), Vector3(dx, yt + 0.45, z1 + 0.6), 3.0, 1.0)
		m.box(color_mat(Color("#7a6a50")), Vector3(dx - 1.55, yt + 0.42, z1 + 0.52), Vector3(dx + 1.55, yt + 0.48, z1 + 0.62))
		_prop("arbusto", Vector3(dx - 2.95, base, z1 + 1.3))
		_prop("arbusto", Vector3(dx + 2.95, base, z1 + 1.3))
	else:
		# farolito junto a la puerta
		var lx := dx + pw / 2 + 0.35
		m.box(color_mat(Color("#2a2a34")), Vector3(lx - 0.1, y0 + 1.55, z1), Vector3(lx + 0.1, y0 + 1.95, z1 + 0.18))
		m.box(color_mat(Color("#ffd890"), 2.5), Vector3(lx - 0.07, y0 + 1.6, z1 + 0.05), Vector3(lx + 0.07, y0 + 1.88, z1 + 0.2))
		_luz(Vector3(lx, y0 + 1.75, z1 + 0.45), 1.1, 3.2)
	if e.get("barriles", false):
		var bm := mat("madera_clara")
		var bx := x1 - 0.35
		_barril(m, bm, Vector3(bx, 0, z1 + 0.45))
		_barril(m, bm, Vector3(bx - 0.62, 0, z1 + 0.55))
		m.box(mat("madera"), Vector3(bx - 0.3, 0, z1 + 0.95), Vector3(bx + 0.25, 0.5, z1 + 1.45), Vector2(1, 1))
	if not gym:
		_prop("arbusto", Vector3(x0 + 0.25, 0, z1 + 0.5), 0.9)

func _barril(m: Malla, bm: Material, c: Vector3) -> void:
	var n := 10
	var r := 0.26
	var h := 0.72
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := c + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := c + Vector3(cos(a1) * r, 0, sin(a1) * r)
		var nn := Vector3(cos((a0 + a1) / 2), 0, sin((a0 + a1) / 2))
		m.quad(bm, p0, p1, p1 + Vector3(0, h, 0), p0 + Vector3(0, h, 0), Vector2(float(i) / n, 0.7), Vector2(float(i + 1) / n, 0), nn)
	var top := color_mat(Color("#8a6038"))
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		m.tri(top, c + Vector3(0, h, 0), c + Vector3(cos(a0) * r, h, sin(a0) * r), c + Vector3(cos(a1) * r, h, sin(a1) * r), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector3.UP)
	var aro := color_mat(Color("#3a3a40"))
	for hy in [0.12, 0.58]:
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var q0 := c + Vector3(cos(a0) * (r + 0.015), hy, sin(a0) * (r + 0.015))
			var q1 := c + Vector3(cos(a1) * (r + 0.015), hy, sin(a1) * (r + 0.015))
			m.quad(aro, q0, q1, q1 + Vector3(0, 0.05, 0), q0 + Vector3(0, 0.05, 0), Vector2.ZERO, Vector2.ONE, Vector3(cos((a0 + a1) / 2), 0, sin((a0 + a1) / 2)))

func _toldo(m: Malla, name: String, cx: float, y: float, z: float, w: float) -> void:
	var tm := mat(name, true)
	var d := 0.55
	var h := 0.75
	m.quad(tm, Vector3(cx - w / 2, y - h * 0.6, z + d), Vector3(cx + w / 2, y - h * 0.6, z + d), Vector3(cx + w / 2, y, z), Vector3(cx - w / 2, y, z), Vector2(0, 1), Vector2(w / 2.0, 0))

# ---------------------------------------------------------------- personajes
func add_actor(a: Actor) -> void:
	a.in3d = true
	var piv := Node3D.new()
	var q := MeshInstance3D.new()
	q.mesh = QuadMesh.new()
	var m := ShaderMaterial.new()
	m.shader = sprite_sh
	q.material_override = m
	piv.add_child(q)
	add_child(piv)
	var blob := MeshInstance3D.new()
	var bm := QuadMesh.new()
	bm.size = Vector2(1, 1)
	bm.orientation = PlaneMesh.FACE_Y
	blob.mesh = bm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = tex3("sombra")
	blob.material_override = sm
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(blob)
	# cada figura queda un poquito más atrás que la anterior: dos en el mismo punto nunca se mezclan
	actores.append({"a": a, "piv": piv, "quad": q, "mat": m, "blob": blob, "tex": null, "z": -0.004 * (actores.size() % 12)})

func _halo() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	qm.orientation = PlaneMesh.FACE_Y
	mi.mesh = qm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.albedo_texture = tex3("fx_glow")
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func to3(p: Vector2, h_px := 0.0) -> Vector3:
	return Vector3(p.x / T.x, h_px / T.x / cos(deg_to_rad(pitch)) + alt(p.x / T.x, p.y / T.y), p.y / T.y)

func _process(_dt: float) -> void:
	var ky := 1.0 / cos(deg_to_rad(pitch))
	_cam_alt = lerpf(_cam_alt, alt(target.x, target.z), clampf(_dt * 5.0, 0.0, 1.0))
	for r in actores:
		var a: Actor = r.a
		var t: Texture2D = a.cur_tex
		var on := t != null and not a.faded and a.is_visible_in_tree()
		r.piv.visible = on
		r.blob.visible = on and a.appear > 0.05
		if not on:
			if r.has("aura"):
				r.aura.visible = false
			continue
		if t != r.tex:
			r.tex = t
			r.mat.set_shader_parameter("tex", t)
			var sz := t.get_size()
			(r.quad.mesh as QuadMesh).size = sz / 32.0
			r.quad.position = Vector3((sz.x / 2 - a.anchor.x) / 32.0, (a.anchor.y - sz.y / 2) / 32.0, 0)
		r.mat.set_shader_parameter("flash", a.flash)
		var s := a.px_scale * clampf(a.appear, 0.0, 1.0)
		r.piv.scale = Vector3(s * a.estira.x, s * ky * a.estira.y, s)
		var ground := a.position + a.slide + a.empuje
		# altura del terreno, suavizada: al saltar un borde baja con una caída corta, en la rampa sube parejo
		var at := alt(ground.x / T.x, ground.y / T.y)
		var ant: float = r.get("alt", INF)
		var ah := at if (a.sin_suavizar or ant == INF or absf(at - ant) > 1.2) else move_toward(ant, at, _dt * (6.0 if at < ant else 3.0))
		r["alt"] = ah
		var dalt := ah - at
		r.piv.position = to3(ground, a.hop) + Vector3(0, dalt, a.z_bias + r.z)
		# punto de la cabeza en pantalla: el globito y la marca (!/?) van ahí, sin irse de lado con la perspectiva
		a.cabeza = cam3.unproject_position(r.piv.position + Vector3(0, a.anchor.y / 32.0 * s * ky, 0))
		var bw := a.shadow_w / 10.0 * clampf(1.0 - a.hop / 80.0, 0.3, 1.0) * clampf(a.appear, 0.0, 1.0)
		r.blob.position = to3(ground) + Vector3(0, 0.02 + dalt, 0)
		r.blob.scale = Vector3(bw * 0.75, 1, bw * 0.5)
		if a.aura.a > 0.0:   # halo rojo de los alfas, que late
			if not r.has("aura"):
				r.aura = _halo()
			var k := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.005)
			r.aura.visible = true
			r.aura.position = to3(ground) + Vector3(0, 0.03, 0)
			var hs := (0.9 + a.px_scale * 1.1) * clampf(a.appear, 0.0, 1.0)
			r.aura.scale = Vector3(hs, 1, hs * 0.7)
			(r.aura.material_override as StandardMaterial3D).albedo_color = Color(a.aura.r, a.aura.g, a.aura.b, a.aura.a * k)
		elif r.has("aura"):
			r.aura.visible = false

# ---------------------------------------------------------------- cámara
func aim(t2: Vector2, off := Vector2.ZERO) -> void:
	target = Vector3(t2.x / T.x, _cam_alt, t2.y / T.y)
	var p := deg_to_rad(pitch)
	var look := target + Vector3(0, lift, 0)
	cam3.position = look + Vector3(0, sin(p), cos(p)) * dist
	cam3.look_at(look, Vector3.UP)
	cam3.h_offset = off.x / T.x * 0.6
	cam3.v_offset = -off.y / T.x * 0.6

## Transformación para dibujar efectos 2D encima, alineados con el mundo 3D cerca del punto que mira la cámara.
## ref: el punto donde la alineación es exacta (en combate, el centro de la arena; si no, lo que mira la cámara)
func overlay(ref := Vector3.INF) -> Transform2D:
	var r := target if ref == Vector3.INF else ref
	var sa := cam3.unproject_position(r)
	var sx := cam3.unproject_position(r + Vector3(1, 0, 0))
	var sz := cam3.unproject_position(r + Vector3(0, 0, 1))
	var ax := (sx - sa) / T.x
	var az := (sz - sa) / T.y
	var o := sa - ax * (r.x * T.x) - az * (r.z * T.y)
	return Transform2D(ax, az, o)

## Pasto alto (parte jugable): matas en un rectángulo de casillas, todas en un solo dibujo
## (MultiMesh), así no suman llamadas de dibujo.
func pasto_alto(r: Rect2) -> void:
	var t := Arte.tex("res://arte/tex3d/hierba_alta.png")
	var qm := QuadMesh.new()
	qm.size = t.get_size() / 32.0 * 0.8
	qm.center_offset = Vector3(0, qm.size.y / 2.0, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = qm
	var pts: Array = []
	var rr := RandomNumberGenerator.new()
	rr.seed = 9
	var y := r.position.y + 0.15
	while y < r.end.y:
		var x := r.position.x + 0.15 + rr.randf() * 0.2
		while x < r.end.x:
			var px: float = x + rr.randf_range(-0.1, 0.1)
			var pz: float = y + rr.randf_range(-0.06, 0.06)
			pts.append(Vector3(px, alt(px, pz), pz))
			x += 0.42
		y += 0.3
	mm.instance_count = pts.size()
	for i in pts.size():
		var s := rr.randf_range(0.85, 1.15)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s * (1.0 if rr.randf() < 0.5 else -1.0), s * 1.25, s)), pts[i]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = sprite_mat(t, Color.WHITE, false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_pastos.append([mm, pts])

## matitas de pasto sueltas sobre el pasto corto (antes el suelo se veía plano, como un papel pintado):
## salen donde la pintura del suelo es verde, en manchones (más donde el ruido sube), en una sola llamada
func _matitas() -> void:
	var img: Image = tex3(L.get("suelo", "suelo_villa")).get_image()
	if img == null:
		return
	if img.is_compressed():
		img.decompress()
	var t := Arte.tex("res://arte/tex3d/hierba_alta.png")
	var qm := QuadMesh.new()
	qm.size = t.get_size() / 32.0 * 0.34
	qm.center_offset = Vector3(0, qm.size.y / 2.0, 0)
	var ruido := FastNoiseLite.new()
	ruido.seed = 21
	ruido.frequency = 0.18
	var rr := RandomNumberGenerator.new()
	rr.seed = 33
	var pts: Array = []
	for y in L.rows.size():
		var row := String(L.rows[y])
		for x in row.length():
			if row[x] != ".":
				continue
			var c := img.get_pixel(clampi(int((x + 0.5) / W * img.get_width()), 0, img.get_width() - 1), clampi(int((y + 0.5) / Hh * img.get_height()), 0, img.get_height() - 1))
			if not (c.g > c.r * 1.12 and c.g > c.b * 1.2):
				continue   # solo sobre pasto (no en caminos, plazas ni arena)
			var n := int(clampf((ruido.get_noise_2d(x, y) + 0.45) * 5.0, 0.0, 4.0))
			for k in n:
				var px: float = x + rr.randf_range(0.1, 0.9)
				var pz: float = y + rr.randf_range(0.15, 0.95)
				pts.append(Vector3(px, alt(px, pz), pz))
	if pts.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = qm
	mm.instance_count = pts.size()
	for i in pts.size():
		var s := rr.randf_range(0.7, 1.2)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s * (1.0 if rr.randf() < 0.5 else -1.0), s, s)), pts[i]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = sprite_mat(t, Color(0.82, 0.92, 0.74), false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

var _pastos: Array = []   # [multimesh, puntos] de cada parche de hierba alta (para quemarla en combate)
## la hierba alta de esa casilla se quema: sus matas desaparecen (hasta que vuelves a entrar al mapa)
func quemar_pasto(t: Vector2i) -> void:
	for par in _pastos:
		var mm: MultiMesh = par[0]
		var pts: Array = par[1]
		for i in pts.size():
			var q: Vector3 = pts[i]
			if int(floor(q.x)) == t.x and int(floor(q.z)) == t.y:
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.001, 0.001, 0.001)), q))
