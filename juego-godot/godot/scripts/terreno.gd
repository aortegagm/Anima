class_name Terreno
extends Node3D
## Terreno vivo en combate (como js/combat2.js): el fuego prende la hierba alta y se propaga, lo
## eléctrico electrifica el agua. Quien pisa fuego o agua electrificada recibe daño (menos los de
## ese tipo). La hierba quemada queda chamuscada hasta que sales del mapa.

var j   # jugar.gd
var m   # main.gd
var fuegos := {}     # Vector2i -> {t, prop, nodo}
var chispas := {}    # Vector2i -> {t, nodo}
var quemados := {}   # Vector2i -> true
var rng := RandomNumberGenerator.new()
var _dano_t := {}    # luchador -> segundos hasta el próximo daño

func _init(jugar) -> void:
	j = jugar
	m = jugar.m
	rng.randomize()

func limpiar() -> void:
	for k in fuegos:
		if is_instance_valid(fuegos[k].nodo):
			fuegos[k].nodo.queue_free()
	for k in chispas:
		if is_instance_valid(chispas[k].nodo):
			chispas[k].nodo.queue_free()
	for c in get_children():
		c.queue_free()
	fuegos = {}
	chispas = {}
	quemados = {}

func _ch(t: Vector2i) -> String:
	if t.y < 0 or t.y >= m.L.rows.size():
		return ""
	var row := String(m.L.rows[t.y])
	return row[t.x] if t.x >= 0 and t.x < row.length() else ""

func es_pasto(t: Vector2i) -> bool:
	return _ch(t) == "," and not quemados.has(t)

## prende la casilla (solo hierba alta; como máximo 30 fuegos a la vez)
func prender(t: Vector2i) -> void:
	if not es_pasto(t) or fuegos.has(t) or fuegos.size() >= 30:
		return
	var fx3: Efectos3D = m.fx3
	var n := Node3D.new()
	n.position = Vector3(t.x + 0.5, 0.05, t.y + 0.5)
	add_child(n)
	var llama := fx3.trail(n, {"tex": "fx_llama", "frames": 8, "n": 14, "life": 0.6, "r": 0.34, "dir": Vector3.UP, "spread": 10.0, "v": Vector2(0.7, 1.5), "g": Vector3(0, 0.9, 0), "s": Vector2(0.55, 0.95), "grad": fx3.grad(Efectos3D.FUEGO)})
	llama.emitting = true
	var humo := fx3.trail(n, {"tex": "fx_humo", "add": false, "n": 3, "life": 1.4, "r": 0.25, "dir": Vector3.UP, "spread": 15.0, "v": Vector2(0.4, 0.8), "g": Vector3(0, 0.6, 0), "s": Vector2(0.4, 0.8), "curve": fx3.curva([Vector2(0, 0.5), Vector2(1, 1.4)]), "grad": fx3.grad([Color(0.3, 0.27, 0.25, 0.0), Color(0.3, 0.27, 0.25, 0.35), Color(0.5, 0.5, 0.5, 0.0)], [0.0, 0.2, 1.0])})
	humo.position = Vector3(0, 0.5, 0)
	humo.emitting = true
	var g := fx3._bill("fx_glow", Color(1, 0.42, 0.14, 0.4), 1.4, true, false)
	g.position = Vector3(0, 0.45, 0.15)
	var ch: CPUParticles3D = fx3.trail(n, {"tex": "fx_chispa", "n": 4, "life": 0.9, "r": 0.3, "dir": Vector3.UP, "spread": 25.0, "v": Vector2(0.8, 1.8), "g": Vector3(0, 0.6, 0), "s": Vector2(0.05, 0.1), "grad": fx3.grad([Color(1, 0.9, 0.5, 1), Color(1, 0.4, 0.1, 0)])})
	ch.emitting = true
	n.add_child(g)
	fuegos[t] = {"t": rng.randf_range(3.5, 5.0), "prop": 0.7, "nodo": n, "glow": g}

## electrifica el agua alrededor (2,5 s)
func electrificar(t: Vector2i, r := 1) -> void:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var q := t + Vector2i(dx, dy)
			if _ch(q) != "~":
				continue
			if chispas.has(q):
				chispas[q].t = 2.5
				continue
			var n := Node3D.new()
			n.position = Vector3(q.x + 0.5, 0.08, q.y + 0.5)
			add_child(n)
			var p: CPUParticles3D = m.fx3.trail(n, {"tex": "fx_chispa", "n": 6, "life": 0.25, "r": 0.45, "v": Vector2(0.5, 2.0), "s": Vector2(0.08, 0.16), "grad": m.fx3.grad([Color.WHITE, Color(1, 0.95, 0.4, 1), Color(1, 0.9, 0.3, 0)])})
			p.emitting = true
			chispas[q] = {"t": 2.5, "nodo": n}

## un ataque de fuego o eléctrico que pega en p (posición del mapa en píxeles)
func impacto(tipo: String, p: Vector2, fuerte := false) -> void:
	var t := Vector2i(int(floor(p.x / Main.T.x)), int(floor(p.y / Main.T.y)))
	if tipo == "fuego":
		var lluvia := Reloj.es_lluvia(Reloj.clima_en(m.L))
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var q := t + Vector2i(dx, dy)
				if rng.randf() < (0.65 if q == t else (0.35 if fuerte else 0.15)) * (0.4 if lluvia else 1.0):
					prender(q)
	elif tipo == "electrico":
		electrificar(t, 1)

func tick(dt: float, luchadores: Array) -> void:
	if fuegos.is_empty() and chispas.is_empty():
		return
	var lluvia := Reloj.es_lluvia(Reloj.clima_en(m.L))
	var nuevos: Array = []
	var apagar: Array = []
	for k in fuegos:
		var f: Dictionary = fuegos[k]
		f.t -= dt * (2.2 if lluvia else 1.0)
		f.prop -= dt
		f.glow.scale = Vector3.ONE * (1.0 + 0.15 * sin(Time.get_ticks_msec() * 0.02 + k.x))
		if f.prop <= 0.0:
			f.prop = 0.8
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if rng.randf() < (0.08 if lluvia else 0.3):
					nuevos.append(k + d)
		if f.t <= 0.0:
			apagar.append(k)
	for k in apagar:
		_quemar(k)
	for k in nuevos:
		prender(k)
	var fin: Array = []
	for k in chispas:
		chispas[k].t -= dt
		if chispas[k].t <= 0.0:
			fin.append(k)
	for k in fin:
		chispas[k].nodo.queue_free()
		chispas.erase(k)
	# daño a quien esté encima (una vez por segundo)
	for f in luchadores:
		if f.is_empty() or f.caido:
			continue
		var p: Vector2 = f.a.position
		var t := Vector2i(int(floor(p.x / Main.T.x)), int(floor((p.y - 2.0) / Main.T.y)))
		var quema: bool = fuegos.has(t) and not "fuego" in f.tipos
		var choque := false
		if not "electrico" in f.tipos:
			for k in chispas:
				if absf(k.x + 0.5 - p.x / Main.T.x) < 0.9 and absf(k.y + 0.5 - p.y / Main.T.y) < 0.9:
					choque = true
					break
		var key: String = f.lado
		_dano_t[key] = float(_dano_t.get(key, 0.0)) - dt
		if (quema or choque) and _dano_t[key] <= 0.0:
			_dano_t[key] = 1.0
			j.dano_terreno(f, maxi(1, int(f.max * (0.05 if quema else 0.06))), Color("#ff9040") if quema else Color("#fff070"))

func _quemar(t: Vector2i) -> void:
	var f: Dictionary = fuegos[t]
	fuegos.erase(t)
	var n: Node3D = f.nodo
	for c in n.get_children():
		if c is CPUParticles3D:
			c.emitting = false
	f.glow.visible = false
	get_tree().create_timer(1.5).timeout.connect(n.queue_free)
	quemados[t] = true
	m.mundo.quemar_pasto(t)
	# suelo chamuscado
	if _mat_quemado == null:
		_mat_quemado = StandardMaterial3D.new()
		_mat_quemado.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_quemado.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_quemado.albedo_texture = m.mundo.tex3("fx_glow")
		_mat_quemado.albedo_color = Color(0.22, 0.14, 0.08, 0.62)
		_malla_quemado = QuadMesh.new()
		_malla_quemado.size = Vector2(1.9, 1.5)
		_malla_quemado.orientation = PlaneMesh.FACE_Y
	var mi := MeshInstance3D.new()
	mi.mesh = _malla_quemado
	mi.material_override = _mat_quemado
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(t.x + 0.5, 0.03, t.y + 0.5)
	mi.rotation.y = rng.randf() * TAU
	add_child(mi)
	# brasas que se apagan de a poco
	var b: CPUParticles3D = m.fx3.trail(mi, {"tex": "fx_glow", "n": 3, "life": 1.2, "r": 0.4, "v": Vector2(0.05, 0.2), "s": Vector2(0.06, 0.12), "grad": m.fx3.grad([Color(1, 0.5, 0.15, 0), Color(1, 0.45, 0.12, 0.9), Color(0.6, 0.2, 0.05, 0)], [0.0, 0.3, 1.0])})
	b.emitting = true
	get_tree().create_timer(6.0).timeout.connect(func():
		if is_instance_valid(b):
			b.emitting = false)

var _mat_quemado: StandardMaterial3D
var _malla_quemado: QuadMesh
