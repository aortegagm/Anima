class_name Maqueta
extends SubViewport
## Mapa de la región como maqueta en relieve (como js/regionmap3d.js, con más detalle): montañas
## nevadas, volcán con lava y humo, bosques de árboles de verdad, lago y mar con oleaje y espuma,
## pueblos en miniatura con tejados de su color, cueva, torre, caminos pintados sobre el terreno y
## nubes que pasan y dan sombra. La cámara se desliza hacia el lugar elegido.
## El terreno y su pintura salen de tools/maqueta_region.py. 1 unidad = 10 píxeles del mapa (320×240).

const U := 10.0
const ANCHO := 32.0
const FONDO := 24.0

var j    # jugar.gd
var ch2 := false
var _alto: Image
var cam: Camera3D
var _cam_t := Vector2(16, 13.2)
var _nodos := {}         # id -> {p: Vector3, grupo: Node3D}
var _anillo: MeshInstance3D
var _pin: MeshInstance3D
var _jugador: Sprite3D
var _nubes: Array = []
var _humo: CPUParticles3D
var _agua_mat: ShaderMaterial
var _orbe: MeshInstance3D
var _t := 0.0
var sel := ""
var aqui := ""

func _init(jugar) -> void:
	j = jugar
	ch2 = j.flags.get("chapter1_done", false)
	own_world_3d = true
	size = Vector2i(1278, 720)
	msaa_3d = Viewport.MSAA_2X
	render_target_update_mode = SubViewport.UPDATE_ALWAYS

func _ready() -> void:
	_armar()
	j.m.get_viewport().disable_3d = true   # el mundo de atrás queda tapado: no se dibuja mientras miras el mapa

func _exit_tree() -> void:
	if is_instance_valid(j) and is_instance_valid(j.m):
		j.m.get_viewport().disable_3d = false

# ---------------------------------------------------------------- terreno
func alto(px: float, py: float) -> float:
	var x := clampi(int(round(px)), 0, _alto.get_width() - 1)
	var y := clampi(int(round(py)), 0, _alto.get_height() - 1)
	var c := _alto.get_pixel(x, y)
	return (c.r8 * 256 + c.g8) / 65535.0 * 5.0 - 1.0

func _alto_suave(px: float, py: float) -> float:
	var x0 := floorf(px)
	var y0 := floorf(py)
	var fx := px - x0
	var fy := py - y0
	return lerpf(lerpf(alto(x0, y0), alto(x0 + 1, y0), fx), lerpf(alto(x0, y0 + 1), alto(x0 + 1, y0 + 1), fx), fy)

func _tex(ruta: String, pixel := true) -> Texture2D:
	var img: Image = (load(ruta) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	if pixel:
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _armar() -> void:
	var sufijo := "2" if ch2 else "1"
	_alto = (load("res://arte/menu/maqueta_alto_%s.png" % sufijo) as Texture2D).get_image()
	if _alto.is_compressed():
		_alto.decompress()
	var raiz := Node3D.new()
	add_child(raiz)
	# ambiente: un fondo azul de noche de mesa, luz de cielo y niebla suave a lo lejos
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#16203a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b8c8f0")
	env.ambient_light_energy = 0.42
	env.fog_enabled = true
	env.fog_light_color = Color("#2a3c66")
	env.fog_density = 0.006
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.92
	var we := WorldEnvironment.new()
	we.environment = env
	raiz.add_child(we)
	var sol := DirectionalLight3D.new()
	sol.light_color = Color("#fff0d8")
	sol.light_energy = 1.05
	sol.shadow_enabled = true
	sol.shadow_blur = 1.5
	sol.directional_shadow_max_distance = 70.0
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	raiz.add_child(sol)
	sol.look_at_from_position(Vector3(6, 18, -6), Vector3(16, 0, 12), Vector3.UP)
	# terreno
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var NX := 160
	var NY := 120
	for yi in NY + 1:
		for xi in NX + 1:
			var px := float(xi) / NX * 320.0
			var py := float(yi) / NY * 240.0
			st.set_uv(Vector2(px / 320.0, py / 240.0))
			st.add_vertex(Vector3(px / U, alto(px, py), py / U))
	for yi in NY:
		for xi in NX:
			var a := yi * (NX + 1) + xi
			var b := a + 1
			var d := a + NX + 1
			var e := d + 1
			st.add_index(a); st.add_index(b); st.add_index(d)
			st.add_index(b); st.add_index(e); st.add_index(d)
	st.generate_normals()
	var tierra := MeshInstance3D.new()
	tierra.mesh = st.commit()
	var tm := StandardMaterial3D.new()
	tm.albedo_texture = _tex("res://arte/menu/maqueta_color_%s.png" % sufijo)
	tm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	tm.roughness = 1.0
	tierra.material_override = tm
	raiz.add_child(tierra)
	# base de la maqueta y marco de madera
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(ANCHO + 3.0, 1.2, FONDO + 3.0)
	base.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("#3a2a20")
	base.material_override = bmat
	base.position = Vector3(16, -1.2, 12)
	raiz.add_child(base)
	var mad := StandardMaterial3D.new()
	mad.albedo_texture = _tex("res://arte/tex3d/madera.png")
	mad.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mad.uv1_triplanar = true
	mad.uv1_scale = Vector3(0.6, 0.6, 0.6)
	mad.albedo_color = Color("#c89870")
	for lado in 4:
		var mk := MeshInstance3D.new()
		var b2 := BoxMesh.new()
		var horiz := lado < 2
		b2.size = Vector3(ANCHO + 3.0, 0.5, 0.75) if horiz else Vector3(0.75, 0.5, FONDO + 1.5)
		mk.mesh = b2
		mk.material_override = mad
		mk.position = Vector3(16, -0.05, -1.125 if lado == 0 else FONDO + 1.125) if horiz else Vector3(-1.125 if lado == 2 else ANCHO + 1.125, -0.05, 12)
		raiz.add_child(mk)
	# agua: oleaje, espuma en la orilla y destellos
	var agua := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(ANCHO + 1.5, FONDO + 1.5)
	pm.subdivide_width = 40
	pm.subdivide_depth = 30
	agua.mesh = pm
	agua.position = Vector3(16, 0.0, 12)
	_agua_mat = ShaderMaterial.new()
	_agua_mat.shader = load("res://shaders/maqueta_agua.gdshader")
	var at := ImageTexture.create_from_image(_alto)
	_agua_mat.set_shader_parameter("alto", at)
	agua.material_override = _agua_mat
	agua.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(agua)
	_arboles(raiz)
	_caminos(raiz)
	_lugares(raiz)
	_efectos(raiz)
	# cámara
	cam = Camera3D.new()
	cam.fov = 34.0
	cam.near = 1.0
	cam.far = 200.0
	raiz.add_child(cam)
	_poner_camara(1.0)

# ---------------------------------------------------------------- árboles (billboards con los dibujos del juego)
func _arboles(raiz: Node3D) -> void:
	var datos: Dictionary = Arte.json("res://datos/maqueta.json")
	var tipos := {"arbol": ["res://arte/props/arbol1.png", 1.15, Color.WHITE],
		"pino": ["res://arte/props/pino1.png", 1.3, Color.WHITE],
		"seco": ["res://arte/props/pino2.png", 1.0, Color("#a890c8")]}
	for k in tipos:
		var lista: Array = datos.get("arboles", []).filter(func(a): return a[2] == k)
		if lista.is_empty():
			continue
		var tex := _tex(tipos[k][0])
		var alto_m: float = tipos[k][1]
		var q := QuadMesh.new()
		var asp := float(tex.get_width()) / tex.get_height()
		q.size = Vector2(alto_m * asp, alto_m)
		q.center_offset = Vector3(0, alto_m / 2.0, 0)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.albedo_color = tipos[k][2]
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.5
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		mat.billboard_keep_scale = true
		mat.roughness = 1.0
		q.material = mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = q
		mm.instance_count = lista.size()
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in lista.size():
			var a: Array = lista[i]
			var s := rng.randf_range(0.8, 1.15)
			var tr := Transform3D(Basis().scaled(Vector3(s, s, s)), Vector3(a[0] / U, _alto_suave(a[0], a[1]) - 0.03, a[1] / U))
			mm.set_instance_transform(i, tr)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		raiz.add_child(mi)

# ---------------------------------------------------------------- caminos pintados sobre el terreno
func _caminos(raiz: Node3D) -> void:
	var D: Dictionary = Region.D
	var V: Dictionary = j.visitados
	var borde := SurfaceTool.new()
	borde.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tierra := SurfaceTool.new()
	tierra.begin(Mesh.PRIMITIVE_TRIANGLES)
	var punt := SurfaceTool.new()
	punt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hay := [false, false, false]
	for l in D.links:
		if not (D.nodes.has(l[0]) and D.nodes.has(l[1])) or not Region.visible(j, l[0]) or not Region.visible(j, l[1]):
			continue
		var A := Vector2(D.nodes[l[0]].x, D.nodes[l[0]].y)
		var B := Vector2(D.nodes[l[1]].x, D.nodes[l[1]].y)
		var visto: bool = V.has(l[0]) or V.has(l[1])
		var n := int(A.distance_to(B) / 2.0) + 2
		for i in n:
			var p0 := A.lerp(B, float(i) / n)
			var p1 := A.lerp(B, float(i + 1) / n)
			if visto:
				_tira(borde, p0, p1, 0.2, 0.035)
				_tira(tierra, p0, p1, 0.11, 0.045)
				hay[0] = true
			elif i % 2 == 0:
				_tira(punt, p0, p1, 0.09, 0.04)
				hay[2] = true
	var cols := [Color("#4a3420"), Color("#f4e2a8"), Color(0.95, 0.9, 0.78)]
	var sts := [borde, tierra, punt]
	for i in 3:
		if not hay[0 if i < 2 else 2]:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = sts[i].commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = cols[i]
		mat.roughness = 1.0
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(mi)

func _tira(st: SurfaceTool, p0: Vector2, p1: Vector2, ancho: float, sobre: float) -> void:
	var d := (p1 - p0).normalized()
	var nrm := Vector2(-d.y, d.x) * ancho * U / 2.0
	var q := [p0 + nrm, p0 - nrm, p1 - nrm, p1 + nrm]
	var v := []
	for p in q:
		v.append(Vector3(p.x / U, maxf(0.02, _alto_suave(p.x, p.y)) + sobre, p.y / U))
	st.set_normal(Vector3.UP)
	st.add_vertex(v[0]); st.add_vertex(v[1]); st.add_vertex(v[2])
	st.add_vertex(v[0]); st.add_vertex(v[2]); st.add_vertex(v[3])

# ---------------------------------------------------------------- lugares
func _mat(c: Color, emite := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	if emite > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emite
	return m

## todas las casitas, rocas y letreros van juntos en una sola malla con colores por vértice
## (una sola llamada de dibujo en vez de cien)
var _st: SurfaceTool

func _sumar(prim: PrimitiveMesh, tr: Transform3D, c: Color) -> void:
	var a := prim.get_mesh_arrays()
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in ix:
		_st.set_color(c)
		_st.set_normal((tr.basis * ns[i]).normalized())
		_st.add_vertex(tr * vs[i])

func _caja(padre: Node3D, tam: Vector3, pos: Vector3, c: Color) -> void:
	var b := BoxMesh.new()
	b.size = tam
	_sumar(b, _tr_de(padre) * Transform3D(Basis(), pos), c)

func _techo(padre: Node3D, tam: Vector3, pos: Vector3, c: Color) -> void:
	var p := PrismMesh.new()
	p.size = tam
	_sumar(p, _tr_de(padre) * Transform3D(Basis(), pos), c)

## transformación acumulada de un nodo todavía suelto (sin contar la raíz)
func _tr_de(n: Node3D) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p is Node3D and p.get_parent() is Node3D:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t

func _lugares(raiz: Node3D) -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lugares2(raiz)
	var mi := MeshInstance3D.new()
	mi.mesh = _st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	mi.material_override = m
	raiz.add_child(mi)

func _lugares2(raiz: Node3D) -> void:
	var D: Dictionary = Region.D
	var V: Dictionary = j.visitados
	for id in D.nodes:
		if not Region.visible(j, id):
			continue
		var nd: Dictionary = D.nodes[id]
		var visto: bool = V.has(id)
		var g := Node3D.new()
		var y := maxf(0.05, _alto_suave(nd.x, nd.y))
		g.position = Vector3(nd.x / U, y, nd.y / U)
		raiz.add_child(g)
		_nodos[id] = {"p": g.position, "grupo": g}
		var techo := Color(D.geo.ROOFS.get(id, "#d86048")) if visto else Color("#9a90a0")
		var pared := Color("#f4ead8") if visto else Color("#c8c0c8")
		match nd.kind:
			"town":
				# plaza de tierra, casitas alrededor y la más grande (el gimnasio) al fondo
				var cm := CylinderMesh.new()
				cm.top_radius = 0.62
				cm.bottom_radius = 0.66
				cm.height = 0.06
				cm.radial_segments = 16
				_sumar(cm, _tr_de(g), Color("#d8c08a") if visto else Color("#b0a8a0"))
				var casas := [[-0.34, 0.08, 1.0, 0.0], [0.3, -0.24, 0.92, 0.3], [0.06, 0.38, 0.8, -0.2], [0.44, 0.28, 0.72, 0.1], [-0.2, -0.36, 1.25, 0.0]]
				for i in casas.size():
					var c: Array = casas[i]
					var s: float = c[2]
					var h := Node3D.new()
					h.position = Vector3(c[0], 0.03, c[1])
					h.rotation.y = c[3]
					g.add_child(h)
					var gym := i == 4
					_caja(h, Vector3(0.34, 0.24, 0.28) * s, Vector3(0, 0.12 * s, 0), pared if not gym else pared.darkened(0.08))
					_techo(h, Vector3(0.42, 0.2, 0.34) * s, Vector3(0, 0.24 * s + 0.1 * s, 0), techo if not gym else techo.darkened(0.25))
					_caja(h, Vector3(0.07, 0.11, 0.01) * s, Vector3(0, 0.055 * s, 0.141 * s), Color("#6a4a30"))
				# farolito que brilla
				_caja(g, Vector3(0.03, 0.2, 0.03), Vector3(0.0, 0.1, 0.0), Color("#3a2a20"))
				_caja(g, Vector3(0.06, 0.06, 0.06), Vector3(0.0, 0.22, 0.0), Color("#fff0a0"))
			"cave":
				var sm := SphereMesh.new()
				sm.radius = 0.5
				sm.height = 0.7
				sm.radial_segments = 7
				sm.rings = 4
				_sumar(sm, _tr_de(g) * Transform3D(Basis(), Vector3(0, 0.15, 0)), Color("#7a6a58") if visto else Color("#8a8090"))
				_caja(g, Vector3(0.24, 0.2, 0.05), Vector3(0, 0.1, 0.42), Color("#100808"))
			"tower":
				var t := MeshInstance3D.new()
				var cy := CylinderMesh.new()
				cy.top_radius = 0.15
				cy.bottom_radius = 0.24
				cy.height = 1.3
				cy.radial_segments = 8
				t.mesh = cy
				t.material_override = _mat(Color("#7a4ab0") if visto else Color("#8a8098"))
				t.position.y = 0.65
				g.add_child(t)
				var pu := MeshInstance3D.new()
				var co := CylinderMesh.new()
				co.top_radius = 0.0
				co.bottom_radius = 0.22
				co.height = 0.4
				co.radial_segments = 8
				pu.mesh = co
				pu.material_override = _mat(Color("#3a2458"))
				pu.position.y = 1.5
				g.add_child(pu)
				_orbe = MeshInstance3D.new()
				var om := SphereMesh.new()
				om.radius = 0.08
				om.height = 0.16
				_orbe.mesh = om
				_orbe.material_override = _mat(Color("#e0a0ff"), 3.0)
				_orbe.position.y = 1.78
				g.add_child(_orbe)
				var ol := OmniLight3D.new()
				ol.light_color = Color("#d090ff")
				ol.omni_range = 2.5
				ol.light_energy = 1.2
				ol.position.y = 1.78
				g.add_child(ol)
			"forest":
				pass   # ya tiene sus árboles; basta la marca del lugar
			_:
				# letrero de la ruta
				_caja(g, Vector3(0.04, 0.22, 0.04), Vector3(0, 0.11, 0), Color("#5a3a20"))
				_caja(g, Vector3(0.22, 0.1, 0.03), Vector3(0, 0.2, 0), Color("#e8c880") if visto else Color("#b0a890"))

# ---------------------------------------------------------------- humo, lava, nubes, niebla, marcas
func _bill(tex: Texture2D, tam: float, col: Color, aditivo := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	if aditivo:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

func _efectos(raiz: Node3D) -> void:
	var D: Dictionary = Region.D
	if ch2:   # el volcán humea y la lava brilla
		var vp := Vector3(238 / U, alto(238, 176) + 0.1, 176 / U)
		_humo = CPUParticles3D.new()
		_humo.amount = 22
		_humo.lifetime = 4.0
		_humo.preprocess = 4.0
		_humo.direction = Vector3(0.3, 1, -0.1)
		_humo.spread = 12.0
		_humo.gravity = Vector3(0.25, 0.35, -0.05)
		_humo.initial_velocity_min = 0.4
		_humo.initial_velocity_max = 0.7
		_humo.scale_amount_min = 0.8
		_humo.scale_amount_max = 1.4
		var curva := Curve.new()
		curva.add_point(Vector2(0, 0.4))
		curva.add_point(Vector2(1, 2.2))
		_humo.scale_amount_curve = curva
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color(0.55, 0.5, 0.52, 0.0), Color(0.55, 0.5, 0.52, 0.55), Color(0.7, 0.68, 0.7, 0.0)])
		grad.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
		_humo.color_ramp = grad
		var q := QuadMesh.new()
		q.size = Vector2(0.9, 0.9)
		q.material = _bill(_tex("res://arte/tex3d/fx_humo.png"), 0.9, Color.WHITE)
		(q.material as StandardMaterial3D).vertex_color_use_as_albedo = true
		_humo.mesh = q
		_humo.position = vp
		raiz.add_child(_humo)
		var lava := OmniLight3D.new()
		lava.light_color = Color("#ff7a30")
		lava.omni_range = 3.5
		lava.light_energy = 2.0
		lava.position = vp + Vector3(0, 0.3, 0)
		raiz.add_child(lava)
	# nubes que pasan (una copia invisible con recorte da la sombra en el suelo)
	var nt := Menu.nube()
	for i in 6:
		var n := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(5.0, 2.6)
		q.orientation = PlaneMesh.FACE_Y
		n.mesh = q
		var m := StandardMaterial3D.new()
		m.albedo_texture = nt
		m.albedo_color = Color(1, 1, 1, 0.38)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var nube := Node3D.new()
		nube.add_child(n)
		nube.position = Vector3(fmod(i * 9.3, 34.0), 5.5 + (i % 3) * 0.6, fmod(i * 7.1, 24.0))
		raiz.add_child(nube)
		_nubes.append(nube)
	# niebla sobre lo que falta por descubrir (capítulo 2)
	if not ch2:
		var puntos := []
		for id in D.nodes:
			if not Region.visible(j, id):
				puntos.append([D.nodes[id].x, D.nodes[id].y, 1.6])
		for b in D.geo.BIOMES:
			if b.k in ["volcano", "dusk"]:
				puntos.append([b.x, b.y, b.r / U * 0.9 + 0.4])
		for p in puntos:
			for k in 3:
				var f := Sprite3D.new()
				f.texture = nt
				f.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				f.modulate = Color(0.92, 0.94, 1.0, 0.7)
				f.pixel_size = float(p[2]) * 1.5 / 128.0
				f.position = Vector3(p[0] / U + (k - 1) * float(p[2]) * 0.45, 1.0 + k * 0.3, p[1] / U + (k % 2 - 0.5) * float(p[2]) * 0.4)
				f.shaded = false
				f.transparent = true
				raiz.add_child(f)
	# anillo del lugar elegido, rombo dorado que gira y el entrenador donde estás
	_anillo = MeshInstance3D.new()
	var aq := QuadMesh.new()
	aq.size = Vector2(1.9, 1.9)
	aq.orientation = PlaneMesh.FACE_Y
	_anillo.mesh = aq
	var am := StandardMaterial3D.new()
	am.albedo_texture = _tex("res://arte/tex3d/fx_anillo.png")
	am.albedo_color = Color(1, 0.9, 0.5, 1)
	am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	am.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	am.no_depth_test = true
	_anillo.material_override = am
	_anillo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(_anillo)
	_pin = MeshInstance3D.new()
	var pm := SphereMesh.new()
	pm.radius = 0.2
	pm.height = 0.5
	pm.radial_segments = 4
	pm.rings = 2
	_pin.mesh = pm
	var pmat := _mat(Color("#ffd048"), 0.7)
	_pin.material_override = pmat
	raiz.add_child(_pin)
	var fr: Array = Arte.frames("gente", "player", "reposo", "frente")
	_jugador = Sprite3D.new()
	if not fr.is_empty():
		_jugador.texture = fr[0]
	_jugador.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_jugador.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_jugador.pixel_size = 1.1 / 67.0
	_jugador.offset = Vector2(0, 28)
	_jugador.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	raiz.add_child(_jugador)

# ---------------------------------------------------------------- cada cuadro
func _poner_camara(k: float) -> void:
	var n: Dictionary = _nodos.get(sel, {})
	var meta := Vector2(16, 13.0)
	if not n.is_empty():
		meta = Vector2(16 + (n.p.x - 16) * 0.14, 13.0 + (n.p.z - 12) * 0.1)
	_cam_t = _cam_t.lerp(meta, k)
	cam.position = Vector3(_cam_t.x, 31.0, _cam_t.y + 20.5)
	cam.look_at(Vector3(_cam_t.x, 0, _cam_t.y - 0.2), Vector3.UP)

func _process(dt: float) -> void:
	if cam == null:
		return
	_t += dt
	_poner_camara(minf(1.0, dt * 4.0))
	_agua_mat.set_shader_parameter("t", _t)
	for nb in _nubes:
		nb.position.x += dt * 0.6
		if nb.position.x > 40.0:
			nb.position.x = -8.0
	if _orbe:
		(_orbe.material_override as StandardMaterial3D).emission_energy_multiplier = 2.5 + sin(_t * 4.0) * 1.2
	var n: Dictionary = _nodos.get(sel, {})
	_anillo.visible = not n.is_empty()
	_pin.visible = not n.is_empty()
	if not n.is_empty():
		var k := 1.0 + 0.1 * sin(_t * 6.0)
		_anillo.position = n.p + Vector3(0, 0.08, 0)
		_anillo.scale = Vector3(k, 1, k)
		_pin.position = n.p + Vector3(0, 1.5 + sin(_t * 3.0) * 0.12, 0)
		_pin.rotation.y = _t * 2.0
	var h: Dictionary = _nodos.get(aqui, {})
	_jugador.visible = not h.is_empty()
	if not h.is_empty():
		_jugador.position = h.p + Vector3(-0.55, 0.05 + absf(sin(_t * 5.0)) * 0.1, 0.45)

## dónde se ve un lugar en la imagen (0..1), para los nombres y los toques
func en_pantalla(id: String, alza := 0.0) -> Vector2:
	var n: Dictionary = _nodos.get(id, {})
	if cam == null or n.is_empty() or cam.is_position_behind(n.p):
		return Vector2(-1, -1)
	var p := cam.unproject_position(n.p + Vector3(0, alza, 0))
	return p / Vector2(size)
