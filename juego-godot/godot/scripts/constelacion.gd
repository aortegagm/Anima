class_name Constelacion
extends Control
## Constelación (prueba 6): el tablero de crecimiento de cada ánima, igual que en el juego actual
## (js/board.js). Con la Esencia que da subir de nivel activas nodos vecinos a los que ya tienes:
## A S D H V suben un 3 % Ataque, Especial, Defensa, PS o Velocidad; las letras minúsculas son
## talentos; M enseña un ataque; K es el nodo clave; L está sellado (necesita una Llave Esencia).
## Los anillos de afuera se abren al evolucionar.
## En el combate de esta prueba ya cuentan: Ataque, Especial, Defensa, los sellados, los talentos
## (menos Vitalidad) y el nodo clave de Psiqui, Guijín y Umbrín. PS, Velocidad, Vitalidad y los
## nodos de ataque nuevo se activan pero aún no hacen efecto.

signal cerrado

static var NODO := {
	"A": ["stat", "atk", "Ataque +3%", 1, "#f06048"],
	"S": ["stat", "esp", "Especial +3%", 1, "#b070f0"],
	"D": ["stat", "def", "Defensa +3%", 1, "#c09060"],
	"H": ["stat", "hp", "PS +3%", 1, "#58c060"],
	"V": ["stat", "vel", "Velocidad +3%", 1, "#f0d040"],
	"f": ["tal", "fuerza", "", 3, ""], "x": ["tal", "ferocidad", "", 3, ""], "u": ["tal", "furia", "", 3, ""],
	"p": ["tal", "punteria", "", 3, ""], "c": ["tal", "celeridad", "", 3, ""], "o": ["tal", "contra", "", 3, ""],
	"v": ["tal", "vitalidad", "", 3, ""], "d": ["tal", "piel", "", 3, ""], "r": ["tal", "regen", "", 3, ""],
	"M": ["move", "", "Nuevo ataque", 3, "#ffffff"],
	"K": ["key", "", "Nodo clave", 5, "#ffd048"],
	"L": ["lock", "", "Nodo sellado: +4% a todo", 2, "#a0e0ff"],
	"@": ["start", "", "Origen", 0, "#ffffff"],
}
## los iniciales nuevos todavía no tienen tablero propio en el juego: usan el de un ánima de su tipo
const PRESTADO := {"tofu": "psiqui", "buppa": "guijin", "parker": "umbrin", "mistofa": "psiqui", "buclon": "guijin", "gatumbra": "umbrin"}
## etapa de evolución: los anillos de afuera del tablero se abren al evolucionar
const ETAPA := {"mistofa": 2, "buclon": 2, "gatumbra": 2}

static var _datos: Dictionary = {}
static var _cache: Dictionary = {}

var j                     # jugar.gd
var k := ""               # especie
var B: Dictionary         # {def, nodes, start}
var sel := 0
var _t := 0.0
var _chispas: Array = []  # [pos, vel, vida, color]
var _anillos: Array = []  # [pos, t, color]
var _detalle: Label
var _titulo: Label
var _boton: Button
var _izq: Label
var _foto: TextureRect
var _fotos: Array = []
var _orig := Vector2(1180, 470)
const DX := 112.0
const DY := 92.0

# ---------------------------------------------------------------- datos
static func datos() -> Dictionary:
	if _datos.is_empty():
		_datos = Arte.json("res://datos/constelaciones.json")
		for ch in NODO:
			if NODO[ch][0] == "tal":
				for br in _datos.talents.values():
					for tl in br.list:
						if tl.key == NODO[ch][1]:
							NODO[ch][2] = tl.name
							NODO[ch][4] = br.color
	return _datos

static func tablero(especie: String) -> Dictionary:
	var d := datos()
	var nombre: String = PRESTADO.get(especie, especie)
	if not d.boards.has(nombre):
		return {}
	if _cache.has(nombre):
		return _cache[nombre]
	var def: Dictionary = d.boards[nombre]
	var R: Array = def.rows
	var nodes: Array = []
	var at := {}
	for y in range(0, R.size(), 2):
		var fila: String = R[y]
		for x in range(0, fila.length(), 2):
			var ch := fila[x]
			if ch == "." or ch == " ":
				continue
			var n := {"id": nodes.size(), "ch": ch, "cx": x / 2.0, "cy": y / 2.0, "links": [], "move": ""}
			nodes.append(n)
			at["%d,%d" % [x, y]] = n
	for y in R.size():
		var fila: String = R[y]
		for x in fila.length():
			var a = null
			var b = null
			if fila[x] == "-":
				a = at.get("%d,%d" % [x - 1, y])
				b = at.get("%d,%d" % [x + 1, y])
			elif fila[x] == "|":
				a = at.get("%d,%d" % [x, y - 1])
				b = at.get("%d,%d" % [x, y + 1])
			if a != null and b != null:
				a.links.append(b.id)
				b.links.append(a.id)
	var mi := 0
	for n in nodes:
		if n.ch == "M" and mi < def.moves.size():
			n.move = def.moves[mi]
			mi += 1
	var start: Dictionary = {}
	for n in nodes:
		if n.ch == "@":
			start = n
	# anillos: distancia desde el origen
	var dist := {start.id: 0}
	var q := [start]
	while not q.is_empty():
		var n: Dictionary = q.pop_front()
		for l in n.links:
			if not dist.has(l):
				dist[l] = dist[n.id] + 1
				q.append(nodes[l])
	var maxd := 1
	for v in dist.values():
		maxd = maxi(maxd, v)
	for n in nodes:
		n.dist = dist.get(n.id, 99)
		n.stage = 1 if n.dist <= maxd * 0.34 else (2 if n.dist <= maxd * 0.67 else 3)
		if n.ch == "K":
			n.stage = 3
		elif n.ch == "L":
			n.stage = maxi(2, n.stage)
	_cache[nombre] = {"def": def, "nodes": nodes, "start": start, "nombre": nombre}
	return _cache[nombre]

## Esencia: igual que el juego (4 puntos cada 5 niveles)
static func puntos(nivel: int, tab: Dictionary, own: Array) -> int:
	var gastado := 0
	for id in own:
		gastado += int(NODO[tab.nodes[id].ch][3])
	return maxi(0, int(floor((nivel - 1) * 0.8)) - gastado)

## bonos de los nodos activados: {"atk": 0.06, "def": 0.03, ...}
static func bonos(especie: String, own: Array) -> Dictionary:
	var out := {"atk": 0.0, "esp": 0.0, "def": 0.0, "hp": 0.0, "vel": 0.0}
	var tab := tablero(especie)
	if tab.is_empty():
		return out
	for id in own:
		var ch: String = tab.nodes[id].ch
		if NODO[ch][0] == "stat":
			out[NODO[ch][1]] += 0.03
		elif ch == "L":
			for s in out:
				out[s] += 0.04
	return out

## rangos de cada talento activado y si tiene el nodo clave: {"fuerza": 1, ..., "clave": true}
static func talentos(especie: String, own: Array) -> Dictionary:
	var out := {"clave": false, "tablero": ""}
	var tab := tablero(especie)
	if tab.is_empty():
		return out
	out.tablero = tab.nombre
	for id in own:
		var ch: String = tab.nodes[id].ch
		if NODO[ch][0] == "tal":
			out[NODO[ch][1]] = int(out.get(NODO[ch][1], 0)) + 1
		elif ch == "K":
			out.clave = true
	return out

# ---------------------------------------------------------------- pantalla
func abrir(jugar) -> void:
	j = jugar
	k = j.inicial
	B = tablero(k)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	position = Vector2.ZERO
	set_deferred("size", Vector2(1920, 1080))   # su padre es una capa (no un Control): sin esto mide 0 y no recibe toques
	mouse_filter = Control.MOUSE_FILTER_STOP
	if B.is_empty():
		queue_free()
		return
	var own := _own()
	sel = B.start.id
	# centra el tablero
	var mn := Vector2(99, 99)
	var mx := Vector2(-99, -99)
	for n in B.nodes:
		mn = Vector2(minf(mn.x, n.cx), minf(mn.y, n.cy))
		mx = Vector2(maxf(mx.x, n.cx), maxf(mx.y, n.cy))
	_orig = Vector2(1220, 440) - (mn + mx) / 2.0 * Vector2(DX, DY)
	# panel izquierdo
	var marco := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.06, 0.14, 0.9)
	sb.border_color = Color(1, 0.86, 0.5, 0.5)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	sb.set_content_margin_all(24)
	marco.add_theme_stylebox_override("panel", sb)
	marco.position = Vector2(40, 40)
	marco.size = Vector2(470, 760)
	add_child(marco)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	marco.add_child(v)
	_titulo = _lbl("", 40, Color(1, 0.9, 0.6))
	v.add_child(_titulo)
	_foto = TextureRect.new()
	_foto.custom_minimum_size = Vector2(300, 240)
	_foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_foto.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fotos = Arte.tira(k, "reposo", "frente")
	v.add_child(_foto)
	_izq = _lbl("", 26, Color(0.85, 0.88, 0.96))
	_izq.autowrap_mode = TextServer.AUTOWRAP_WORD
	_izq.custom_minimum_size = Vector2(420, 0)
	v.add_child(_izq)
	# panel de abajo: el nodo elegido
	var abajo := PanelContainer.new()
	abajo.add_theme_stylebox_override("panel", sb.duplicate())
	abajo.position = Vector2(40, 830)
	abajo.size = Vector2(1840, 210)
	add_child(abajo)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 30)
	abajo.add_child(h)
	_detalle = _lbl("", 28, Color.WHITE)
	_detalle.autowrap_mode = TextServer.AUTOWRAP_WORD
	_detalle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detalle.custom_minimum_size = Vector2(1200, 150)
	h.add_child(_detalle)
	_boton = Medidor._boton("Activar")
	_boton.custom_minimum_size = Vector2(360, 110)
	_boton.pressed.connect(_activar)
	h.add_child(_boton)
	var volver := Medidor._boton("Volver")
	volver.custom_minimum_size = Vector2(240, 90)
	volver.position = Vector2(1640, 30)
	volver.pressed.connect(_cerrar)
	add_child(volver)
	_refrescar()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)

func _own() -> Array:
	if not j.tableros.has(k):
		j.tableros[k] = [B.start.id]
	return j.tableros[k]

func _pos(n: Dictionary) -> Vector2:
	return _orig + Vector2(n.cx * DX, n.cy * DY)

func _col(n: Dictionary) -> Color:
	if n.ch == "M" and n.move != "":
		var mv: Dictionary = datos().moves.get(n.move, {})
		return Color(j.TIPO_COL.get(mv.get("type", "normal"), "#ffffff"))
	return Color(NODO[n.ch][4])

## por qué no se puede activar (o "ok")
func _estado(n: Dictionary) -> String:
	var own := _own()
	if n.id in own:
		return "activo"
	if n.stage > ETAPA.get(k, 1):
		return "etapa"
	var vecino := false
	for l in n.links:
		if l in own:
			vecino = true
	if not vecino:
		return "lejos"
	if puntos(j.nivel_yo, B, own) < int(NODO[n.ch][3]):
		return "esencia"
	if n.ch == "L" and j.mochila.get("llave", 0) <= 0:
		return "llave"
	return "ok"

func _texto(n: Dictionary) -> Array:
	var info: Array = NODO[n.ch]
	match info[0]:
		"move":
			var mv: Dictionary = datos().moves.get(n.move, {})
			return ["Ataque: %s" % mv.get("name", "?"), "Aprende %s (potencia %s). %s" % [mv.get("name", "?"), str(mv.get("pow", "-")), mv.get("desc", "")]]
		"key":
			return ["Clave: %s" % B.def.key.name, B.def.key.desc]
		"tal":
			var desc := ""
			for br in datos().talents.values():
				for tl in br.list:
					if tl.key == info[1]:
						desc = String(tl.desc).replace(" por rango", "")
			return ["Talento: %s" % info[2], desc]
		"start":
			return ["Origen", "Aquí empieza el camino de %s. Activa los nodos vecinos con Esencia." % j.ANIMA[k][0]]
	return [info[2], "Sube un 3 %% su %s." % info[2].split(" ")[0].to_lower() if info[0] == "stat" else "Sube un 4 % todas sus estadísticas. Necesita una Llave Esencia (la sueltan los alfas y los jefes)."]

func _refrescar() -> void:
	var own := _own()
	var pts := puntos(j.nivel_yo, B, own)
	_titulo.text = "%s\n«%s»" % [j.ANIMA[k][0], B.def.name]
	var bo := bonos(k, own)
	var lineas := ["Nivel %d" % j.nivel_yo, "Esencia: %d" % pts, "Nodos activos: %d de %d" % [own.size(), B.nodes.size()], ""]
	for s in [["atk", "Ataque"], ["esp", "Especial"], ["def", "Defensa"], ["hp", "PS"], ["vel", "Velocidad"]]:
		if bo[s[0]] > 0.0:
			lineas.append("%s +%d %%" % [s[1], int(round(bo[s[0]] * 100))])
	if bo.hp > 0.0 or bo.vel > 0.0:
		lineas.append("(PS y Velocidad aún no cambian el combate de esta prueba.)")
	var ta := talentos(k, own)
	var tl: Array = []
	for key in ta:
		if key != "clave" and key != "tablero":
			for ch in NODO:
				if NODO[ch][1] == key:
					tl.append("%s ×%d" % [NODO[ch][2], ta[key]])
					break
	if not tl.is_empty():
		lineas.append("Talentos: " + ", ".join(tl))
	if ta.clave:
		lineas.append("Clave: " + B.def.key.name)
	if PRESTADO.has(k):
		lineas.append("")
		lineas.append("(Por ahora usa la forma del tablero de %s.)" % j.ANIMA.get(PRESTADO[k], [PRESTADO[k]])[0])
	_izq.text = "\n".join(lineas)
	var n: Dictionary = B.nodes[sel]
	var tx := _texto(n)
	var e := _estado(n)
	var costo := int(NODO[n.ch][3])
	var pie: String = {"activo": "Ya está activo.", "etapa": "Se abre cuando %s evolucione." % j.ANIMA[k][0],
		"lejos": "Primero activa un nodo vecino.", "esencia": "Te falta Esencia (cuesta %d). Sube de nivel para ganar más." % costo,
		"llave": "Necesitas una Llave Esencia.", "ok": "Cuesta %d de Esencia." % costo}[e]
	_detalle.text = "%s\n%s\n%s" % [tx[0], tx[1], pie]
	_boton.text = "Activar (%d)" % costo if e != "activo" else "Activo"
	_boton.disabled = e != "ok"
	queue_redraw()

func _activar() -> void:
	var n: Dictionary = B.nodes[sel]
	if _estado(n) != "ok":
		return
	_own().append(n.id)
	if n.ch == "L":
		j.mochila.llave -= 1
	var p := _pos(n)
	var c := _col(n)
	for i in 28:
		var a := randf() * TAU
		_chispas.append([p, Vector2(cos(a), sin(a)) * randf_range(120, 420), randf_range(0.5, 1.0), c])
	_anillos.append([p, 0.0, c])
	j.m.sfx("aparece", -6.0)
	_refrescar()

func _cerrar() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.15)
	await tw.finished
	cerrado.emit()
	queue_free()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var best := -1
		var bd := 60.0
		for n in B.nodes:
			var d: float = _pos(n).distance_to(ev.position)
			if d < bd:
				bd = d
				best = n.id
		if best >= 0:
			sel = best
			j.m.sfx("blip", -10.0)
			_refrescar()

func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_cerrar()

func elegir(id: int) -> void:   # para el jugador automático
	sel = id
	_refrescar()

func activar_elegido() -> void:
	_activar()

func _process(dt: float) -> void:
	_t += dt
	if _foto and not _fotos.is_empty():
		_foto.texture = _fotos[int(_t * 6.0) % _fotos.size()]
	for c in _chispas:
		c[0] += c[1] * dt
		c[1] *= exp(-3.0 * dt)
		c[2] -= dt
	_chispas = _chispas.filter(func(c): return c[2] > 0.0)
	for a in _anillos:
		a[1] += dt
	_anillos = _anillos.filter(func(a): return a[1] < 0.7)
	queue_redraw()

# ---------------------------------------------------------------- dibujo
func _draw() -> void:
	if B.is_empty():
		return
	var sz := Vector2(1920, 1080)
	draw_rect(Rect2(Vector2.ZERO, sz), Color("#080614"))
	# nebulosa con los colores del tipo
	var tipos: Array = j.ANIMA[k][1]
	var c1 := Color(j.TIPO_COL[tipos[0]])
	var c2 := Color(j.TIPO_COL[tipos[min(1, tipos.size() - 1)]])
	var rr := RandomNumberGenerator.new()
	rr.seed = hash(k)
	for i in 16:
		var cc := (c1 if i % 3 != 0 else c2).lerp(Color("#1a1040"), rr.randf_range(0.35, 0.65))
		var cp := Vector2(rr.randf_range(560, 1880), rr.randf_range(40, 800))
		var r := rr.randf_range(90, 260)
		for s in 5:
			draw_circle(cp + Vector2(sin(_t * 0.2 + i) * 6, 0), r * (1.0 - s * 0.18), Color(cc, 0.05))
	for i in 220:
		var b := rr.randf()
		var sp := Vector2(rr.randf() * sz.x, rr.randf() * sz.y)
		var tw := 0.6 + 0.4 * sin(_t * (1.0 + b * 3.0) + i)
		draw_rect(Rect2(sp, Vector2(3, 3) if b > 0.92 else Vector2(2, 2)), Color("#c8c0ff" if b > 0.9 else ("#5a5490" if b > 0.6 else "#2e2a50"), tw))
	var own := _own()
	# líneas
	for n in B.nodes:
		for l in n.links:
			if l < n.id:
				continue
			var m2: Dictionary = B.nodes[l]
			var ambos: bool = n.id in own and l in own
			var uno: bool = n.id in own or l in own
			var col := Color(1, 0.85, 0.45, 0.95) if ambos else (Color(0.7, 0.7, 1, 0.45) if uno else Color(0.35, 0.33, 0.6, 0.35))
			draw_line(_pos(n), _pos(m2), col, 6.0 if ambos else 3.0, true)
	# nodos
	for n in B.nodes:
		var p := _pos(n)
		var col := _col(n)
		var e := _estado(n)
		var r := 22.0
		match NODO[n.ch][0]:
			"tal", "move":
				r = 28.0
			"key":
				r = 34.0
			"start":
				r = 30.0
		if e == "activo":
			draw_circle(p, r * 1.9, Color(col, 0.16 + 0.05 * sin(_t * 2.0 + n.id)))
			draw_circle(p, r, col)
			draw_circle(p, r * 0.45, Color(1, 1, 1, 0.9))
		elif e == "ok":
			var pul := 0.5 + 0.5 * sin(_t * 4.0 + n.id)
			draw_circle(p, r, Color(col.darkened(0.55), 0.95))
			draw_arc(p, r + 6 + pul * 5, 0, TAU, 40, Color(col, 0.6 + 0.4 * pul), 4.0, true)
		elif e == "etapa":
			draw_circle(p, r * 0.8, Color(0.16, 0.15, 0.28, 0.9))
			draw_arc(p, r * 0.8, 0, TAU, 32, Color(0.4, 0.38, 0.6, 0.6), 2.0, true)
		else:
			draw_circle(p, r, Color(col.darkened(0.7), 0.9))
			draw_arc(p, r, 0, TAU, 32, Color(col, 0.5), 3.0, true)
		if n.ch == "K":
			_estrella(p, r * 1.3, Color(1, 0.85, 0.3, 1.0 if e == "activo" else 0.55))
		elif n.ch == "L":
			draw_rect(Rect2(p - Vector2(9, 4), Vector2(18, 14)), Color(1, 1, 1, 0.85))
			draw_arc(p - Vector2(0, 5), 7, PI, TAU, 12, Color(1, 1, 1, 0.85), 3.0)
		elif n.ch == "M":
			for a in 4:
				var an := a * PI / 2.0 + _t
				draw_line(p, p + Vector2(cos(an), sin(an)) * r * 0.7, Color(1, 1, 1, 0.7), 3.0)
		if n.id == sel:
			draw_arc(p, r + 14, 0, TAU, 48, Color(1, 1, 1, 0.9), 3.0, true)
	for a in _anillos:
		var k2: float = a[1] / 0.7
		draw_arc(a[0], 30 + k2 * 140, 0, TAU, 48, Color(a[2], 1.0 - k2), 6.0 * (1.0 - k2) + 1.0, true)
	for c in _chispas:
		draw_circle(c[0], 4.0 * c[2] + 1.0, Color(c[3].lightened(0.3), clampf(c[2], 0.0, 1.0)))

func _estrella(p: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := i * PI / 4.0 - PI / 2.0
		var rad := r if i % 2 == 0 else r * 0.35
		pts.append(p + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(pts, col)

func _lbl(s: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l
