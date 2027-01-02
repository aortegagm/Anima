class_name Constelacion
extends Menu
## Constelación (prueba 6): el tablero de crecimiento de cada ánima, igual que en el juego actual
## (js/board.js). Con la Esencia que da subir de nivel activas nodos vecinos a los que ya tienes:
## A S D H V suben un 3 % Ataque, Especial, Defensa, PS o Velocidad; las letras minúsculas son
## talentos; M enseña un ataque; K es el nodo clave; L está sellado (necesita una Llave Esencia).
## Los anillos de afuera se abren al evolucionar.
## En el combate de esta prueba ya cuentan: Ataque, Especial, Defensa, los sellados, los talentos
## (Vitalidad: +6 % de PS), PS (+3 %), Velocidad (+3 % al moverse y recargar), el nodo clave y los
## ataques nuevos (se aprenden al activar el nodo). Tofu, Buppa y Parker tienen tablero propio.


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
## los iniciales tienen tablero propio (datos/constelaciones.json); al evolucionar siguen con el mismo
const PRESTADO := {"mistofa": "tofu", "buclon": "buppa", "gatumbra": "parker"}
## etapa de evolución: los anillos de afuera del tablero se abren al evolucionar
const ETAPA := {"mistofa": 2, "buclon": 2, "gatumbra": 2}

static var _datos: Dictionary = {}
static var _glow: Texture2D      # halo redondo y suave (blanco al centro, transparente afuera)

static func glow() -> Texture2D:
	if _glow == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 256
		t.height = 256
		_glow = t
	return _glow

func _brillo(p: Vector2, r: float, col: Color) -> void:
	I(glow(), p.x - r, p.y - r, r * 2.0, r * 2.0, col)
static var _cache: Dictionary = {}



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


# ================================================================ pantalla
## Igual que la del juego en JavaScript (js/board_ui.js): a la izquierda el retrato (o la
## demostración del ataque), Esencia, Llaves y bonos; al centro el tablero sobre una nebulosa del
## color del ánima; abajo el nodo elegido. Para el celular: botón ACTIVAR, tocar dos veces un nodo
## lo activa, y la demostración del ataque se abre en grande al tocarla.
var k := ""                 # especie
var B: Dictionary           # {def, nodes, start}
var sel := 0
var _chispas: Array = []    # [pos, vel, vida, color] (en puntos del juego)
var _anillos: Array = []    # [pos, t, color, grande]
var _luz := -1              # nodo recién activado (destello)
var _luz_t := 0.0
var _sacude := 0.0
var _bo := Vector2.ZERO     # origen del tablero
var _dx := 36.0
var _dy := 22.0
var _demo_t := 0.0
var _grande := false        # demostración en grande
var _aprende := ""          # ataque por aprender: ventanita para elegir cuál olvidar
var _blanco := "pipio"      # ánima de práctica de la demostración
var _tiras := {}            # cuadros ya cortados (cortarlos en cada cuadro los dejaba grises)

func _tira(esp: String, accion: String, vista: String) -> Array:
	var key := esp + accion + vista
	if not _tiras.has(key):
		_tiras[key] = Arte.tira(esp, accion, vista)
	return _tiras[key]

func abrir(jugar) -> void:
	j = jugar
	_cargar()
	k = j.inicial
	B = tablero(k)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	position = Vector2.ZERO
	set_deferred("size", get_viewport().get_visible_rect().size)   # su padre es una capa (no un Control): sin esto mide 0 y no recibe toques
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if B.is_empty():
		queue_free()
		return
	_own()
	sel = B.start.id
	_blanco = "larvita" if k == "pipio" else "pipio"
	# centra el tablero en la zona libre (de x 116 a 426, de y 20 a 182)
	var mn := Vector2(99, 99)
	var mx := Vector2(-99, -99)
	for n in B.nodes:
		mn = Vector2(minf(mn.x, n.cx), minf(mn.y, n.cy))
		mx = Vector2(maxf(mx.x, n.cx), maxf(mx.y, n.cy))
	_dx = minf(36.0, 280.0 / maxf(1.0, mx.x - mn.x))
	_dy = minf(22.0, 140.0 / maxf(1.0, mx.y - mn.y))
	_bo = Vector2(270, 102) - (mn + mx) / 2.0 * Vector2(_dx, _dy)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)

func _own() -> Array:
	if not j.tableros.has(k):
		j.tableros[k] = [B.start.id]
	return j.tableros[k]

func _pos(n: Dictionary) -> Vector2:
	return (_bo + Vector2(n.cx * _dx, n.cy * _dy)).round()

func _mvdat(n: Dictionary) -> Dictionary:
	return datos().moves.get(n.move, {})

## clave del ataque en el combate (la Constelación a veces lo llama distinto)
func _clave(n: Dictionary) -> String:
	return j.MOV_TABLERO.get(n.move, n.move)

func _col(n: Dictionary) -> Color:
	if n.ch == "M" and n.move != "":
		return Color(j.TIPO_COL.get(_mvdat(n).get("type", "normal"), "#ffffff"))
	return Color(NODO[n.ch][4])

func _etapa() -> int:
	return ETAPA.get(k, 1)

## por qué no se puede activar (o "ok")
func _estado(n: Dictionary) -> String:
	var own := _own()
	if n.id in own:
		return "activo"
	if n.stage > _etapa():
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

func _sabe(n: Dictionary) -> bool:
	return _clave(n) in j.movs_de(k)

func _texto(n: Dictionary) -> Array:
	var info: Array = NODO[n.ch]
	match info[0]:
		"move":
			var mv := _mvdat(n)
			var tipo: String = TIPOS.get(mv.get("type", "normal"), ["?"])[0]
			var pot := "potencia %d" % int(mv.get("pow", 0)) if int(mv.get("pow", 0)) > 0 else "apoyo"
			return ["Ataque: %s" % mv.get("name", "?"), "Aprende %s (%s, %s). %s" % [mv.get("name", "?"), tipo, pot, mv.get("desc", "")]]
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
			return ["Origen", "Aquí empieza %s. Activa sus vecinos con Esencia." % B.def.name]
		"lock":
			return ["Nodo sellado", "+4 % a todas sus estadísticas. Se abre con una Llave Esencia (la sueltan los alfas y los jefes)."]
	return [info[2], "Mejora permanente: +3 %% de %s." % String(info[2]).split(" ")[0].to_lower()]

# ---------------------------------------------------------------- acciones
func _tocar_nodo(id: int) -> void:
	if sel == id:
		_activar()   # tocar dos veces el mismo nodo lo activa
		return
	sel = id
	_demo_t = 0.0
	_blip(-10.0)

func _activar() -> void:
	var n: Dictionary = B.nodes[sel]
	var e := _estado(n)
	if e == "activo":
		if n.ch == "M" and not _sabe(n):
			_pedir_aprender(n)
		else:
			_blip(-12.0)
		return
	if e != "ok":
		_sacude = 0.25
		j.m.sfx("golpe", -14.0)
		return
	_own().append(n.id)
	if n.ch == "L":
		j.mochila.llave -= 1
	var p := _pos(n)
	var c := _col(n)
	var big: bool = n.ch == "K"
	for i in (40 if big else 16):
		var a := randf() * TAU
		_chispas.append([p, Vector2(cos(a), sin(a)) * randf_range(20, 90 if big else 55), randf_range(0.4, 0.9), c if i % 2 else Color.WHITE])
	_anillos.append([p, 0.0, c, big])
	_luz = n.id
	_luz_t = 0.0
	j.m.sfx("aparece", -6.0)
	if n.ch == "M":
		_pedir_aprender(n)

func _pedir_aprender(n: Dictionary) -> void:
	var mk := _clave(n)
	if not j.MOV.has(mk) or _sabe(n):
		return
	var movs: Array = j.movs_de(k)
	if movs.size() < j.MAX_ATQ:
		j.ataques[k] = movs + [mk]
		_avisar("¡%s aprendió %s!" % [j.ANIMA[k][0], j.MOV[mk][0]])
		return
	_aprende = mk

func _olvidar(i: int) -> void:
	var movs: Array = j.movs_de(k).duplicate()
	var viejo: String = j.MOV[movs[i]][0]
	movs[i] = _aprende
	j.ataques[k] = movs
	_avisar("Olvidó %s y aprendió %s." % [viejo, j.MOV[_aprende][0]])
	_aprende = ""
	j.m.sfx("aparece", -8.0)

func _mover(dx: int, dy: int) -> void:
	var cur: Dictionary = B.nodes[sel]
	var best := -1
	var bs := 1e9
	for n in B.nodes:
		if n.id == cur.id:
			continue
		var vx: float = n.cx - cur.cx
		var vy: float = n.cy - cur.cy
		var along := vx * dx + vy * dy
		if along <= 0:
			continue
		var score := along + absf(vx * dy - vy * dx) * 2.2
		if score < bs:
			bs = score
			best = n.id
	if best >= 0:
		sel = best
		_demo_t = 0.0
		_blip(-10.0)

func _atras() -> void:
	_blip()
	if _aprende != "":
		_aprende = ""
	elif _grande:
		_grande = false
	else:
		_cerrar()

func _input(ev: InputEvent) -> void:
	if not (ev is InputEventKey) or not ev.pressed:
		return
	var kc: int = ev.keycode
	get_viewport().set_input_as_handled()
	if kc in [KEY_ESCAPE, KEY_X, KEY_BACKSPACE, KEY_M]:
		if not ev.echo:
			_atras()
	elif _aprende != "" or _grande:
		if kc in [KEY_ENTER, KEY_SPACE, KEY_Z] and _grande:
			_grande = false
	elif kc in [KEY_LEFT, KEY_A]:
		_mover(-1, 0)
	elif kc in [KEY_RIGHT, KEY_D]:
		_mover(1, 0)
	elif kc in [KEY_UP, KEY_W]:
		_mover(0, -1)
	elif kc in [KEY_DOWN, KEY_S]:
		_mover(0, 1)
	elif kc in [KEY_ENTER, KEY_SPACE, KEY_Z] and not ev.echo:
		_activar()
	elif kc == KEY_I and not ev.echo and B.nodes[sel].ch == "M":
		_grande = true

func elegir(id: int) -> void:   # para el jugador automático
	sel = id
	_demo_t = 0.0

func activar_elegido() -> void:
	_activar()

func _process(dt: float) -> void:
	_t += dt
	_demo_t += dt
	_luz_t += dt
	_aviso_t = maxf(0.0, _aviso_t - dt)
	_sacude = maxf(0.0, _sacude - dt)
	for c in _chispas:
		c[0] += c[1] * dt
		c[1] *= 0.94
		c[2] -= dt
	_chispas = _chispas.filter(func(c): return c[2] > 0.0)
	for a in _anillos:
		a[1] += dt
	_anillos = _anillos.filter(func(a): return a[1] < 0.7)
	queue_redraw()

# ---------------------------------------------------------------- dibujo
func _draw() -> void:
	_marco()
	_zonas = []
	_ox = 0.0
	if B.is_empty():
		return
	_nebulosa()
	_uniones()
	for n in B.nodes:
		_nodo(n)
	if _luz >= 0 and _luz_t < 0.4:
		var p := _pos(B.nodes[_luz])
		C(p.x, p.y, 6 + _luz_t * 10, Color(1, 1, 1, 1.0 - _luz_t / 0.4))
	for a in _anillos:
		var q: float = a[1] / 0.7
		_aro(a[0], 4 + a[1] * (90.0 if a[3] else 40.0), Color(a[2], 1.0 - q), 1.0)
	for c in _chispas:
		R(roundf(c[0].x), roundf(c[0].y), 1, 1, Color(c[3], minf(1.0, c[2] * 2.0)))
	# cabecera
	R(116, 0, 310, 18, "#0a0816")
	R(116, 18, 310, 1, "#2e2850")
	T("CONSTELACIÓN", 122, 6, "#a0a0ff", 0, "#05040c")
	T(B.def.name, 122 + ancho("CONSTELACIÓN") + 6, 6, "#ffffff", 0, "#05040c")
	boton("VOLVER", 364, 2, 58, 14, _atras)
	_lado()
	_detalle()
	if B.nodes[sel].ch == "M":
		_demo(6, 24, 102, 64, false)
		Z(6, 24, 102, 64, func(): _grande = true; _blip())
	if _grande:
		_ventana_demo()
	if _aprende != "":
		_ventana_aprender()
	if _aviso_t > 0.0:
		var w := ancho(_aviso) + 16
		caja(271 - w / 2.0, 150, w, 18, "dark")
		T(_aviso, 271, 156, "#ffe8a0", 1)

func _aro(p: Vector2, r: float, col: Color, grosor: float) -> void:
	draw_arc(p * S, r * S, 0, TAU, 48, col, grosor * S)

func _nebulosa() -> void:
	R(0, 0, 426, 240, "#070512")
	var tipos: Array = j.ANIMA[k][1]
	var c1 := Color(j.TIPO_COL[tipos[0]])
	var c2 := Color(j.TIPO_COL[tipos[mini(1, tipos.size() - 1)]])
	var rr := RandomNumberGenerator.new()
	rr.seed = hash(k)
	# nubes de color: halos grandes y suaves que respiran despacio
	for i in 9:
		var cp := Vector2(130 + rr.randf() * 290, 24 + rr.randf() * 160)
		var r := 45.0 + rr.randf() * 60.0
		var col := (c2 if i % 3 == 0 else c1).lerp(Color("#2a1860"), 0.35 + rr.randf() * 0.3)
		_brillo(cp + Vector2(sin(_t * 0.2 + i) * 3.0, cos(_t * 0.17 + i) * 2.0), r, Color(col, 0.3 + 0.05 * sin(_t * 0.5 + i)))
	# banda de polvo de estrellas cruzando en diagonal
	for i in 70:
		var u := rr.randf()
		var q := Vector2(116 + u * 310, 190 - u * 150 + (rr.randf() - 0.5) * 50)
		R(floorf(q.x), floorf(q.y), 1, 1, Color(0.8, 0.78, 1, 0.12 + rr.randf() * 0.2))
	# la figura del ánima, grande y tenue, como el dibujo de una constelación
	var fig := cuadro(k, 2.0)
	if fig:
		var cx := 270.0
		D(fig, cx, 178 + sin(_t * 0.6) * 2.0, 150, Color(c1.lerp(Color(0.75, 0.72, 1), 0.5), 0.09))
	for i in 150:
		var b := rr.randf()
		R(floorf(rr.randf() * 426), floorf(rr.randf() * 240), 1, 1, "#c8c0ff" if b > 0.9 else ("#5a5490" if b > 0.6 else "#2e2a50"))
	# estrellas grandes que titilan (cruz de luz)
	for i in 9:
		var sp := Vector2(120 + rr.randf() * 300, 22 + rr.randf() * 160)
		var f := 0.5 + 0.5 * sin(_t * (1.3 + i * 0.2) + i * 2.1)
		if f > 0.3:
			var cc := Color(0.86, 0.84, 1, f * 0.8)
			R(sp.x - 2, sp.y, 5, 1, Color(cc, f * 0.45))
			R(sp.x, sp.y - 2, 1, 5, Color(cc, f * 0.45))
			R(sp.x, sp.y, 1, 1, cc)
	# estrellas chicas que titilan y se desplazan despacio
	for i in 40:
		if sin(_t * 2.0 + i * 1.7) > 0.5:
			R(roundf(fmod(i * 97 + 13 + _t * (2 + i % 3), 310.0)) + 116, 20 + (i * 53 + 7) % 164, 1, 1, "#d8d0ff")

func _uniones() -> void:
	var own := _own()
	for n in B.nodes:
		for l in n.links:
			if l < n.id:
				continue
			var m2: Dictionary = B.nodes[l]
			var p1 := _pos(n)
			var p2 := _pos(m2)
			var a: bool = n.id in own
			var b: bool = l in own
			var hor := absf(p1.y - p2.y) < 0.5
			var largo := absf(p2.x - p1.x) if hor else absf(p2.y - p1.y)
			var o := Vector2(minf(p1.x, p2.x), minf(p1.y, p2.y))
			if a and b:
				var g := Color(1, 0.78, 0.38, 0.3)
				if hor:
					R(o.x, o.y - 1, largo, 1, g)
					R(o.x, o.y + 1, largo, 1, g)
					R(o.x, o.y, largo, 1, "#fff0b0")
				else:
					R(o.x - 1, o.y, 1, largo, g)
					R(o.x + 1, o.y, 1, largo, g)
					R(o.x, o.y, 1, largo, "#fff0b0")
				# pulso de energía que recorre la unión
				var ph := roundf(fmod(_t * 0.9 + n.id * 0.37 + l * 0.11, 1.0) * largo)
				var pa := maxf(0.0, ph - 2.0)
				if hor:
					R(o.x + pa, o.y, minf(4.0, largo - pa), 1, Color(1, 1, 1, 0.9))
				else:
					R(o.x, o.y + pa, 1, minf(4.0, largo - pa), Color(1, 1, 1, 0.9))
			else:
				if not (a or b):
					if hor:
						R(o.x, o.y, largo, 1, Color(0.36, 0.33, 0.6, 0.35))
					else:
						R(o.x, o.y, 1, largo, Color(0.36, 0.33, 0.6, 0.35))
					continue
				var paso := 4.0
				var w := 2.0
				var col := "#8a80d0"
				var d := fmod(_t * 6.0, paso) - paso
				while d < largo:
					var d0 := maxf(0.0, d)
					var ww := minf(w + minf(0.0, d), largo - d0)
					if ww > 0.0:
						if hor:
							R(o.x + d0, o.y, ww, 1, col)
						else:
							R(o.x, o.y + d0, 1, ww, col)
					d += paso

func _icono(n: Dictionary) -> Texture2D:
	var info: Array = NODO[n.ch]
	match info[0]:
		"stat", "tal":
			return tex("nodos/" + String(info[1]))
		"move":
			return tex("nodos/move")
		"lock":
			return tex("nodos/lock")
	return null

func _nodo(n: Dictionary) -> void:
	var p := _pos(n)
	var e := _estado(n)
	var tiene := e == "activo"
	var cerrado := e == "etapa"
	var col := _col(n)
	var fondo := Color("#0a0818")
	var tipo: String = NODO[n.ch][0]
	var r := 7.0 if tipo == "key" else (6.0 if tipo == "start" else (4.0 if tipo == "stat" else 5.0))
	if tiene:
		_brillo(p, r + 10.0, Color(col, 0.32 + 0.08 * sin(_t * 2.0 + n.id)))
	elif e == "ok":
		_brillo(p, r + 9.0, Color(col.lerp(Color.WHITE, 0.4), 0.3 + 0.2 * sin(_t * 5.0)))
	if tipo == "key":
		if tiene:
			C(p.x, p.y, 11, Color(col, 0.25 + 0.1 * sin(_t * 3.0)))
		var listo := e == "ok"
		var cc := Color("#ffe070") if tiene else (Color("#3a3450") if cerrado else (Color("#ffd048").lerp(Color.WHITE, 0.3 + 0.3 * sin(_t * 6.0)) if listo else Color("#8a7030")))
		_estrella(p * S, 11.0 * S, fondo)
		_estrella(p * S, 9.5 * S, cc)
		C(p.x, p.y, 1.5, Color.WHITE if tiene else Color("#ffe8a0"))
	else:
		if tiene:
			C(p.x, p.y, r + 4, Color(col, 0.18 + 0.08 * sin(_t * 2.0 + n.id)))
		C(p.x, p.y, r + 1, fondo)
		if tiene:
			C(p.x, p.y, r, col)
			C(p.x - 1, p.y - 1, maxf(1.0, r - 2), col.lightened(0.25))
		else:
			C(p.x, p.y, r, col.lerp(fondo, 0.88 if cerrado else (0.5 if e == "ok" else 0.72)))
		if tipo == "tal":
			_aro(p, r + 1, Color.WHITE if tiene else col.lerp(fondo, 0.8 if cerrado else 0.4), 1.0)
		if not tiene and not cerrado and e in ["ok", "llave", "esencia"]:
			_aro(p, r + 2.5, Color(col, (0.55 + 0.45 * sin(_t * 6.0)) if e == "ok" else 0.4), 1.0)
		var ic := _icono(n)
		if ic:
			C(p.x, p.y, 7, fondo)
			var al := 1.0 if tiene else (0.28 if cerrado else ((0.7 + 0.3 * sin(_t * 6.0)) if e == "ok" else 0.5))
			I(ic, p.x - 8, p.y - 8, 16, 16, Color(1, 1, 1, al))
		elif tipo == "start":
			C(p.x, p.y, r, Color.WHITE)
			C(p.x, p.y, 3, Color("#c8c0ff"))
			C(p.x, p.y, 1.5, Color.WHITE)
	# costo en Esencia: un puntito por punto, debajo del nodo
	var costo := int(NODO[n.ch][3])
	if not tiene and costo > 0:
		var pts := puntos(j.nivel_yo, B, _own())
		var w := costo * 4 - 1
		for i in costo:
			var px := p.x - floorf(w / 2.0) + i * 4
			var py := p.y + r + 3
			R(px - 1, py - 1, 4, 4, "#05040c")
			R(px, py, 2, 2, "#5a5478" if cerrado else ("#ffe060" if i < pts else "#c07a30"))
	if n.id == sel:
		var rr := r + 3 + 2 + roundf(sin(_t * 8.0))
		for sx in [-1, 1]:
			for sy in [-1, 1]:
				var cx: float = p.x + sx * rr
				var cy: float = p.y + sy * rr
				R(cx - (2 if sx > 0 else 0), cy, 3, 1, "#ffffff")
				R(cx, cy - (2 if sy > 0 else 0), 1, 3, "#ffffff")
	Z(p.x - 9, p.y - 9, 18, 18, _tocar_nodo.bind(n.id))

func _estrella(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := i * PI / 4.0 - PI / 2.0
		var rad := r if i % 2 == 0 else r * 0.3
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(pts, col)

## panel izquierdo: retrato, etapa, Esencia, Llaves, bonos y progreso
func _lado() -> void:
	var own := _own()
	R(0, 0, 114, 240, "#0c0a1a")
	R(114, 0, 1, 240, "#2e2850")
	R(115, 0, 1, 240, "#05040c")
	R(0, 0, 114, 18, "#0a0816")
	R(0, 18, 114, 1, "#2e2850")
	T("TU ÁNIMA", 8, 6, "#8a82b8")
	# retrato sobre un disco del color del tipo
	var tc := Color(j.TIPO_COL[j.ANIMA[k][1][0]])
	R(6, 24, 102, 64, tc.lerp(Color("#0c0a1a"), 0.75))
	R(6, 24, 102, 1, tc.lerp(Color.WHITE, 0.2))
	C(57, 60, 26, Color(tc, 0.3))
	for i in 6:
		var a := _t * 0.8 + i * 1.05
		R(roundf(57 + cos(a) * 34), roundf(58 + sin(a) * 18), 1, 1, "#ffffff")
	C(57, 82, 10, Color(0, 0, 0, 0.25))
	D(cuadro(k), 57, 86 + roundf(sin(_t * 2.2)), 58)
	T(j.ANIMA[k][0], 8, 93, "#ffffff", 0, "#05040c")
	T("Nv %d" % j.nivel_yo, 106, 93, "#c8c0e0", 2)
	T("Etapa", 8, 105, "#7a72a0")
	for i in 3:
		C(44 + i * 10, 108, 3, "#0a0818")
		C(44 + i * 10, 108, 2, "#a0e0ff" if i < _etapa() else "#2a2448")
	# Esencia
	var pts := puntos(j.nivel_yo, B, own)
	R(6, 117, 102, 26, "#14102a")
	R(6, 117, 102, 1, "#3a3264")
	_estrella(Vector2(18, 130) * S, 6.5 * S, Color("#ffe060") if pts > 0 else Color("#5a5070"))
	T("Esencia", 28, 120, "#a098c0")
	T(str(pts), 28, 131, "#ffe060" if pts > 0 else "#a098c0", 0, "#05040c")
	var nl: int = j.nivel_yo + 1
	while nl < 101 and floori((nl - 1) * 0.8) == floori((j.nivel_yo - 1) * 0.8):
		nl += 1
	if nl <= 100:
		T("+1 al Nv%d" % nl, 104, 131, "#6a6290", 2)
	# llaves
	var llaves: int = j.mochila.get("llave", 0)
	I(tex("nodos/lock"), 7, 145, 10, 10, Color(1, 1, 1, 1.0 if llaves > 0 else 0.35))
	T("Llaves: %d" % llaves, 20, 148, "#a0e0ff" if llaves > 0 else "#5a5278")
	# bonos del tablero
	T("Bonos", 8, 159, "#ffd048")
	var bo := bonos(k, own)
	var filas := [["atk", "ATQ"], ["esp", "ESP"], ["def", "DEF"], ["hp", "PS"], ["vel", "VEL"]]
	for i in filas.size():
		var v := int(round(bo[filas[i][0]] * 100))
		var x := 8.0 + (i % 2) * 52
		var y := 169.0 + floorf(i / 2.0) * 9
		I(tex("nodos/" + filas[i][0]), x - 1, y - 1, 8, 8, Color(1, 1, 1, 1.0 if v > 0 else 0.3))
		T("%s +%d%%" % [filas[i][1], v], x + 9, y, "#e8e0f8" if v > 0 else "#4a4468")
	var ta := talentos(k, own)
	var ntal := 0
	for key in ta:
		if key != "clave" and key != "tablero":
			ntal += int(ta[key])
	T("Talentos: %d" % ntal, 8, 198, "#e8e0f8" if ntal > 0 else "#4a4468")
	T(("★ " + B.def.key.name) if ta.clave else "★ Clave sin activar", 8, 208, "#ffd048" if ta.clave else "#4a4468")
	var tot: int = B.nodes.size() - 1
	T("Nodos", 8, 220, "#6a6290")
	T("%d/%d" % [own.size() - 1, tot], 106, 220, "#a098c0", 2)
	barra(8, 231, 98, 3, float(own.size() - 1) / maxf(1.0, tot), "#ffe080", "#1a1630")

## recuadro de abajo: el nodo elegido, su costo y qué falta para activarlo
func _detalle() -> void:
	var n: Dictionary = B.nodes[sel]
	var e := _estado(n)
	var tx := _texto(n)
	var col := _col(n)
	var sh := roundf(sin(_sacude * 80.0) * 2.0) if _sacude > 0.0 else 0.0
	var x := 120.0 + sh
	var y := 186.0
	var w := 236.0
	R(x, y, w, 50, "#05040c")
	R(x + 1, y + 1, w - 2, 48, "#141028")
	R(x + 1, y + 1, w - 2, 1, col.lerp(Color("#141028"), 0.3))
	T(tx[0], x + 8, y + 5, "#ffd048" if n.ch == "K" else col.lerp(Color.WHITE, 0.45), 0, "#05040c")
	var costo := int(NODO[n.ch][3])
	if costo > 0:
		var pts := puntos(j.nivel_yo, B, _own())
		for i in costo:
			var gx := x + w - 10 - i * 7
			C(gx, y + 9, 2.5, "#05040c")
			C(gx, y + 9, 2, "#ffe060" if (i < pts or e == "activo") else "#3a3458")
	var lineas := partir(str(tx[1]), int(w) - 16)
	for i in mini(2, lineas.size()):
		T(lineas[i], x + 8, y + 16 + i * 10, "#b8b0d0")
	var msg := ""
	var mc := "#ff8a70"
	match e:
		"activo":
			msg = "✓ Activado" + (" · toca APRENDER" if n.ch == "M" and not _sabe(n) else "")
			mc = "#ffe080"
		"ok":
			msg = "◆ Toca ACTIVAR o el nodo otra vez"
			mc = "#80ff90" if int(_t * 3.0) % 2 else "#50d070"
		"lejos":
			msg = "✗ Debe estar unido a un nodo activado"
		"esencia":
			msg = "✗ Falta Esencia (sube de nivel)"
		"llave":
			msg = "✗ Necesitas una Llave Esencia"
		"etapa":
			msg = "✗ Se abre al evolucionar (etapa %d)" % n.stage
	T(msg, x + 8, y + 37, mc)
	# botón grande para el celular
	var etiqueta := ""
	if e == "ok":
		etiqueta = "ACTIVAR"
	elif e == "activo" and n.ch == "M" and not _sabe(n):
		etiqueta = "APRENDER"
	if etiqueta != "":
		boton(etiqueta, 360, 190, 62, 42, _activar)
	else:
		caja(360, 190, 62, 42, "dark")
		T("✓" if e == "activo" else "—", 391, 207, "#5a5278", 1)

# ---------------------------------------------------------------- demostración del ataque
## Un pequeño combate de mentira: tu ánima suelta el ataque sobre un ánima de práctica, en bucle.
## Cada forma se ve distinta: cuerpo a cuerpo se lanza encima, a distancia dispara, en zona
## marca el suelo del rival y estalla, y los de apoyo la rodean de luz.
func _demo(bx: float, by: float, bw: float, bh: float, grande: bool) -> void:
	var n: Dictionary = B.nodes[sel]
	var mk := _clave(n)
	if not j.MOV.has(mk):
		return
	var d: Array = j.MOV[mk]
	var forma: String = d[4]
	var col := Color(j.TIPO_COL[d[1]])
	var claro := col.lerp(Color.WHITE, 0.5)
	var dur := 2.2
	var q := fmod(_demo_t, dur) / dur
	R(bx, by, bw, bh, "#05040c")
	_degradado(bx + 1, by + 1, bw - 2, bh - 2, col.lerp(Color("#0c0a1a"), 0.82), Color("#0c0a1a"))
	R(bx, by, bw, 1, col)
	var suelo := by + bh * (0.78 if grande else 0.74)
	R(bx + 4, suelo, bw - 8, 1, col.lerp(Color("#0c0a1a"), 0.6))
	var alto := bh * 0.62
	var ax := bx + bw * 0.24
	var tx := bx + bw * 0.78
	var u := bw / 102.0   # escala respecto del recuadro chico
	# tu ánima: se agacha, suelta el ataque estirándose y vuelve
	var ox := 0.0
	var sx := 1.0
	var sy := 1.0
	var accion := "reposo"
	var fq := 0.0
	if forma == "cerca":
		var k2 := clampf((q - 0.1) / 0.35, 0.0, 1.0)
		ox = sin(k2 * PI) * (tx - ax - 22 * u)
		if k2 > 0.0 and k2 < 1.0:
			accion = "atacar"
			fq = k2
	elif q < 0.12:
		var k1 := q / 0.12
		sx = 1.0 + 0.18 * k1
		sy = 1.0 - 0.2 * k1
		ox = -4.0 * u * k1
	elif q < 0.45:
		var k3 := (q - 0.12) / 0.33
		accion = "disparar"
		fq = k3
		var e := 1.0 - k3
		sx = 1.0 + 0.2 * e * e
		sy = 1.0 - 0.12 * e * e
		ox = 6.0 * u * sin(minf(1.0, k3 * 3.0) * PI) * e
	var fr: Array = _tira(k, accion, "lado") if accion != "reposo" else []
	var t1: Texture2D = fr[mini(fr.size() - 1, int(fq * fr.size()))] if not fr.is_empty() else cuadro(k)
	if fr.is_empty() and accion == "reposo":
		var rf: Array = _tira(k, "reposo", "lado")
		t1 = rf[0] if not rf.is_empty() else cuadro(k)
	C(ax + ox, suelo, 9 * u, Color(0, 0, 0, 0.3))
	if t1:
		var szt := t1.get_size()
		var a := alto / szt.y
		var ww := szt.x * a * sx
		var hh := alto * sy
		I(t1, ax + ox - ww / 2.0, suelo + 4 * u - hh, ww, hh)
	# el golpe
	var golpe := 0.0
	match forma:
		"cerca":
			golpe = 1.0 if (q > 0.25 and q < 0.38) else 0.0
		"dist":
			if q > 0.18 and q < 0.5:
				var k4 := (q - 0.18) / 0.32
				var px := lerpf(ax + 14 * u, tx - 8 * u, k4)
				var py := suelo - alto * 0.45 - sin(k4 * PI) * 6 * u
				for s2 in 4:
					C(px - (s2 + 1) * 4 * u, py + sin(_t * 20.0 + s2) * u, (2.2 - s2 * 0.45) * u, Color(col, 0.5 - s2 * 0.1))
				C(px, py, 3.2 * u, col)
				C(px - u, py - u, 1.2 * u, Color.WHITE)
			golpe = 1.0 if (q > 0.5 and q < 0.64) else 0.0
		"zona":
			if q > 0.12 and q < 0.5:
				var k5 := (q - 0.12) / 0.38
				draw_arc(Vector2(tx, suelo) * S, (10 + 4 * sin(_t * 12.0)) * u * S, 0, TAU, 32, Color(col, 0.4 + 0.5 * k5), 1.2 * u * S)
				C(tx, suelo, 10 * u * k5, Color(col, 0.18))
			if q > 0.5 and q < 0.68:
				var k6 := (q - 0.5) / 0.18
				C(tx, suelo - alto * 0.35, (6 + 14 * k6) * u, Color(claro, 0.7 * (1.0 - k6)))
				for i in 8:
					var an := i * TAU / 8.0
					R(tx + cos(an) * 14 * k6 * u, suelo - alto * 0.35 + sin(an) * 10 * k6 * u, u * 1.5, u * 1.5, Color(claro, 1.0 - k6))
			golpe = 1.0 if (q > 0.5 and q < 0.64) else 0.0
		"propio":
			if q > 0.12 and q < 0.8:
				var k7 := (q - 0.12) / 0.68
				for i in 6:
					var an := i * 1.05 + k7 * 6.0
					var rr := (8.0 + k7 * 10.0) * u
					R(ax + cos(an) * rr, suelo - alto * 0.4 + sin(an) * rr * 0.6 - k7 * 8 * u, 2 * u, 2 * u, col if i % 2 else Color.WHITE)
				draw_arc(Vector2(ax, suelo) * S, (6 + k7 * 14) * u * S, 0, TAU, 32, Color(col, 1.0 - k7), u * S)
	# el blanco (otra ánima, mirando hacia la tuya); al recibir el golpe destella y retrocede
	var rb: Array = _tira(_blanco, "golpe" if golpe > 0.0 else "reposo", "izq")
	if rb.is_empty():
		rb = _tira(_blanco, "reposo", "izq")
	var t2: Texture2D = rb[mini(rb.size() - 1, int(fmod(_demo_t * 10.0, rb.size())))] if not rb.is_empty() else null
	var tb := (3.0 * u if golpe > 0.0 else 0.0) + sin(_t * 60.0) * golpe * u
	C(tx + tb, suelo, 9 * u, Color(0, 0, 0, 0.3))
	if t2:
		var sz2 := t2.get_size()
		var a2 := alto * 0.9 / sz2.y
		I(t2, tx + tb - sz2.x * a2 / 2.0, suelo + 4 * u - alto * 0.9, sz2.x * a2, alto * 0.9, Color(2.2, 2.2, 2.2) if golpe > 0.0 and int(_t * 30.0) % 2 == 0 else Color.WHITE)
	if golpe > 0.0:
		for i in 5:
			var an := i * 1.26 + q * 9.0
			R(tx + cos(an) * 10 * u, suelo - alto * 0.4 + sin(an) * 8 * u, u, u, claro)
	if int(d[2]) > 0 and q > 0.5 and q < 0.95 and forma != "propio":
		var k8 := (q - 0.5) / 0.45
		T(str(int(d[2] * 0.4)), tx, suelo - alto - 4 - k8 * 8, Color("#ffffff", 1.0 - k8), 1, Color(0, 0, 0, 1.0 - k8))
	if not grande:
		R(bx + 1, by + bh - 11, bw - 2, 10, "#05040c")
		T("Toca: ver en grande", bx + bw / 2.0, by + bh - 10, claro, 1)

func _ventana_demo() -> void:
	var n: Dictionary = B.nodes[sel]
	var mk := _clave(n)
	if not j.MOV.has(mk):
		_grande = false
		return
	var d: Array = j.MOV[mk]
	var mv := _mvdat(n)
	R(0, 0, 426, 240, Color(0, 0, 0, 0.6))
	caja(58, 16, 310, 208, "dark")
	T(d[0], 70, 24, "#ffffff", 0, "#05040c")
	insignia(d[1], 330, 23)
	_demo(68, 38, 290, 120, true)
	T("Potencia %d" % d[2] if int(d[2]) > 0 else "Apoyo", 70, 166, "#ffe8a0")
	T("Recarga %ss · %s" % [str(d[3]), FORMA.get(d[4], "")], 356, 166, "#a098c0", 2)
	var desc: String = j.MOV_DESC.get(mk, str(mv.get("desc", ""))) + " " + FORMA_TXT.get(d[4], "")
	var lineas := partir(desc, 280)
	for i in mini(3, lineas.size()):
		T(lineas[i], 70, 180 + i * 10, "#c8c0e0")
	T("Toca para cerrar", 213, 212, "#6a6290", 1)
	Z(0, 0, 426, 240, func(): _grande = false; _blip())

## al aprender un ataque nuevo con 4 ya sabidos: elegir cuál olvidar
func _ventana_aprender() -> void:
	R(0, 0, 426, 240, Color(0, 0, 0, 0.6))
	Z(0, 0, 426, 240, func(): pass)
	var nuevo: Array = j.MOV[_aprende]
	caja(98, 34, 230, 176, "dark")
	T("¿Qué ataque olvida para aprender", 213, 42, "#ffffff", 1)
	T(nuevo[0] + "?", 213, 53, Color(j.TIPO_COL[nuevo[1]]).lerp(Color.WHITE, 0.4), 1)
	var movs: Array = j.movs_de(k)
	for i in movs.size():
		var mv: Array = j.MOV[movs[i]]
		var y := 68.0 + i * 26
		caja(110, y, 206, 22, "panel")
		R(111, y + 2, 2, 18, j.TIPO_COL[mv[1]])
		T(mv[0], 118, y + 4, "#2a2236")
		T(("Pot %d" % mv[2]) if int(mv[2]) > 0 else "Apoyo", 118, y + 13, "#8a8098")
		insignia(mv[1], 280, y + 7)
		Z(110, y, 206, 22, _olvidar.bind(i))
	boton("NO APRENDERLO", 148, 176, 130, 16, func(): _aprende = ""; _blip())
