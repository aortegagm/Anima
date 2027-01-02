class_name UI
extends Node2D
## Interfaz en píxeles: cuadro de diálogo con letra que se va escribiendo, barras de vida,
## nombre del ataque, franjas negras de cine, destellos, textos grandes y fundidos.

signal blip

var W := 480.0   # en puntos (la capa está agrandada 4 veces); sigue al ancho de la pantalla
var H := 270.0
const INK := Color("#282030")
const PAPER := Color("#f8f4e8")

var dlg_name := ""
var dlg_text := ""
var dlg_shown := 0.0
var dlg_on := false
var dlg_open := 0.0
var bars := 0.0
var bars_target := 0.0
var flash_c := Color(1, 1, 1, 0)
var fade_a := 0.0
var big := {}
var hp := {}           # side -> {name, lv, hp, max, shown, col}
var hp_on := 0.0
var move_banner := {}  # {s, side, t}
var title := {}
var moves: Array = []   # barra de ataques del jugador: {name, col, cd, max, key, fl}
var dodge := {"cd": 0.0, "max": 1.6, "fl": 0.0}
var moves_on := 0.0
var t := 0.0
# clima y hora (js/clock.js): gotas de lluvia, relámpagos, tinte del atardecer y reloj en la esquina
var lluvia := 0          # cuántas gotas a la vez (0: no llueve)
var tormenta := false
var tinte := Color(0, 0, 0, 0)
var reloj := ""          # "☼ 09:04" en el mundo; vacío en combate y menús
var _gotas: Array = []
var _salpicas: Array = []
var _relampago := 0.0
var _rng := RandomNumberGenerator.new()
## globos de lo que dice la gente sin abrir el cuadro de diálogo (saludos, conversaciones, órdenes
## a su ánima). vida.gd los pone; proyectar lleva un Actor a un punto de la pantalla (o INF si no se ve)
var charlas: Array = []   # {a: Actor, txt, t, dur}
var proyectar := Callable()

## el ancho se toma apenas entra a la escena: antes partía en 480 y, mientras se armaba el mapa
## nuevo, el telón negro dejaba sin tapar la franja derecha de los celulares alargados (ahí se veía
## el mapa a medio armar o el anterior congelado)
func _enter_tree() -> void:
	var vs := get_viewport_rect().size / 4.0
	W = vs.x
	H = vs.y

func charla(a: Actor, txt: String, dur := 2.8) -> void:
	for c in charlas:
		if c.a == a:
			charlas.erase(c)
			break
	charlas.append({"a": a, "txt": txt, "t": 0.0, "dur": dur})

func callar(a: Actor = null) -> void:
	if a == null:
		charlas.clear()
		return
	for c in charlas.duplicate():
		if c.a == a:
			charlas.erase(c)

func hablando(a: Actor) -> bool:
	for c in charlas:
		if c.a == a:
			return true
	return false

func _process(dt: float) -> void:
	var vs := get_viewport_rect().size / 4.0
	W = vs.x
	H = vs.y
	t += dt
	for c in charlas.duplicate():
		c.t += dt
		if c.t >= c.dur or not is_instance_valid(c.a) or not c.a.visible:
			charlas.erase(c)
	dlg_open = move_toward(dlg_open, 1.0 if dlg_on else 0.0, dt * 6.0)
	if dlg_on and dlg_shown < dlg_text.length():
		var before := int(dlg_shown)
		dlg_shown += dt * 38.0
		if int(dlg_shown) != before and int(dlg_shown) % 2 == 0:
			blip.emit()
	bars = move_toward(bars, bars_target, dt * 2.5)
	flash_c.a = max(0.0, flash_c.a - dt * 2.2)
	for k in hp:
		var h: Dictionary = hp[k]
		h.shown = move_toward(h.shown, h.hp, dt * h.max * 0.9)
	if big.size() > 0:
		big.t += dt
		if big.t > big.dur:
			big = {}
	if move_banner.size() > 0:
		move_banner.t += dt
		if move_banner.t > 1.3:
			move_banner = {}
	if title.size() > 0:
		title.t += dt
	for mv in moves:
		mv.cd = maxf(0.0, mv.cd - dt)
		mv.fl = maxf(0.0, mv.fl - dt)
	dodge.cd = maxf(0.0, dodge.cd - dt)
	dodge.fl = maxf(0.0, dodge.fl - dt)
	_clima(dt)
	queue_redraw()

func _clima(dt: float) -> void:
	while _gotas.size() < lluvia:
		_gotas.append([_rng.randf_range(-20, W + 40), _rng.randf_range(-H, H), _rng.randf_range(260, 360), _rng.randi_range(5, 9)])
	if _gotas.size() > lluvia:
		_gotas.resize(lluvia)
	for d in _gotas:
		d[0] -= d[2] * 0.25 * dt
		d[1] += d[2] * dt
		if d[1] > H:
			if _rng.randf() < 0.5:
				_salpicas.append([d[0], _rng.randf_range(20, H), 0.0])
			d[1] = _rng.randf_range(-40, -5)
			d[0] = _rng.randf_range(-10, W + 60)
	for sp in _salpicas:
		sp[2] += dt
	_salpicas = _salpicas.filter(func(sp): return sp[2] < 0.25)
	_relampago = maxf(0.0, _relampago - dt)
	if tormenta and lluvia > 0 and _rng.randf() < dt * 0.08:
		_relampago = 0.35

## El jugador usa el ataque i (o la esquiva con i = -1): tarjeta encendida y recarga.
func use(i: int) -> void:
	if i < 0:
		dodge.cd = dodge.max
		dodge.fl = 0.25
	else:
		moves[i].cd = moves[i].max
		moves[i].fl = 0.25

func _card(r: Rect2, name: String, key: String, col: Color, cd: float, mx: float, fl: float) -> void:
	var ready := cd <= 0.0
	draw_rect(r, Color("#06040c"))
	var inner := r.grow(-1)
	draw_rect(inner, col.darkened(0.32 if ready else 0.62))
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, floorf(inner.size.y / 2.0))), col.darkened(0.15 if ready else 0.52))
	draw_rect(Rect2(inner.position, Vector2(inner.size.x, 1)), col.lightened(0.3) if ready else col.darkened(0.3))
	if not ready:
		var k := minf(1.0, cd / mx)
		draw_rect(Rect2(inner.position, Vector2(inner.size.x, roundf(inner.size.y * k))), Color(0, 0, 0, 0.55))
	# tecla
	var kr := Rect2(inner.position + Vector2(2, 2), Vector2(BitFont.width(key) + 5, 11))
	draw_rect(kr, Color(0, 0, 0, 0.45))
	BitFont.draw(self, key, kr.position + Vector2(3, 2), Color(1, 1, 1, 0.85))
	BitFont.draw(self, name, Vector2(kr.end.x + 4, inner.position.y + 5), Color.WHITE if ready else Color(1, 1, 1, 0.5), Color(0, 0, 0, 0.4))
	if fl > 0.0:
		draw_rect(r, Color(1, 1, 1, fl * 2.4), false, 1.0)
		draw_rect(r.grow(1), Color(1, 0.95, 0.7, fl * 2.0), false, 1.0)

var _pasar := false   # A o B (o tocar la pantalla) durante un diálogo

## Escribe el texto letra por letra. A o B: la primera vez lo muestra entero, la segunda pasa
## al siguiente. Si no se aprieta nada, sigue solo después de un rato (como antes).
func say(who: String, text: String, hold := 1.3) -> void:
	dlg_name = who
	dlg_text = text
	dlg_shown = 0.0
	dlg_on = true
	_pasar = false
	while dlg_shown < text.length():
		if _pasar:
			_pasar = false
			dlg_shown = text.length()
			break
		await Engine.get_main_loop().process_frame
	var espera := hold + text.length() * 0.018
	while espera > 0.0 and not _pasar:
		await Engine.get_main_loop().process_frame
		espera -= get_process_delta_time()
	_pasar = false

func avanzar(atras := false) -> void:
	if not opciones.is_empty():
		_op_elegida = opciones.size() - 1 if atras else op_sel
		return
	if dlg_on:
		_pasar = true

## Pregunta con opciones (p. ej. Sí / No): devuelve el número de la elegida.
## Se toca la opción, o se mueve con arriba/abajo y se elige con A; B elige la última (No, Cancelar).
var opciones: Array = []
var op_sel := 0
var _op_elegida := -1
var _op_rects: Array = []
func preguntar(who: String, text: String, ops: Array) -> int:
	dlg_name = who
	dlg_text = text
	dlg_shown = text.length()
	dlg_on = true
	opciones = ops
	op_sel = 0
	_op_elegida = -1
	if OS.get_environment("BOT") != "" or Config.recorrido:
		await get_tree().create_timer(0.6).timeout
		_op_elegida = 0
	while _op_elegida < 0:
		await Engine.get_main_loop().process_frame
	var r := _op_elegida
	opciones = []
	_op_rects = []
	blip.emit()
	return r

func _input(ev: InputEvent) -> void:
	if opciones.is_empty():
		return
	if ev.is_action_pressed("ui_up"):
		op_sel = (op_sel + opciones.size() - 1) % opciones.size()
	elif ev.is_action_pressed("ui_down"):
		op_sel = (op_sel + 1) % opciones.size()

## un toque en la pantalla mientras hay opciones (lo llama controles.gd): elige la tocada
func tocar(pos: Vector2) -> bool:
	if opciones.is_empty():
		return false
	var q: Vector2 = get_global_transform_with_canvas().affine_inverse() * pos
	for i in _op_rects.size():
		if (_op_rects[i] as Rect2).grow(3).has_point(q):
			op_sel = i
			_op_elegida = i
	return true

func close_dialog() -> void:
	dlg_on = false
	await get_tree().create_timer(0.2).timeout

func flash(c := Color.WHITE, a := 1.0) -> void:
	flash_c = Color(c.r, c.g, c.b, a)

func show_big(s: String, col: Color, dur := 1.4, sub := "") -> void:
	big = {"s": s, "col": col, "t": 0.0, "dur": dur, "sub": sub}

func set_hp(side: String, name: String, lv: int, v: float, mx: float, col: Color) -> void:
	hp[side] = {"name": name, "lv": lv, "hp": v, "max": mx, "shown": v, "col": col}

func damage(side: String, v: float) -> void:
	hp[side].hp = maxf(0.0, hp[side].hp - v)

func banner(s: String, side: String, col: Color) -> void:
	move_banner = {"s": s, "side": side, "t": 0.0, "col": col}

func _wrap(s: String, maxw: int) -> Array:
	var lines := []
	var cur := ""
	for word in s.split(" "):
		var test := word if cur == "" else cur + " " + word
		if BitFont.width(test) > maxw and cur != "":
			lines.append(cur)
			cur = word
		else:
			cur = test
	if cur != "":
		lines.append(cur)
	return lines

func _dibujar_charlas() -> void:
	if charlas.is_empty() or dlg_on or bars > 0.1 or fade_a > 0.3 or not proyectar.is_valid():
		return
	var puestos: Array = []
	var orden := charlas.duplicate()
	orden.sort_custom(func(x, y): return x.a.position.y > y.a.position.y)   # los de adelante primero
	for c in orden:
		var p: Vector2 = proyectar.call(c.a)
		if not p.is_finite() or p.x < -40 or p.x > W + 40 or p.y < -10 or p.y > H + 40:
			continue
		var lineas := _wrap(String(c.txt), 96)
		var ancho := 0
		for l in lineas:
			ancho = maxi(ancho, BitFont.width(l))
		var r := Rect2(0, 0, ancho + 9, lineas.size() * 10 + 5)
		r.position = Vector2(roundf(p.x - r.size.x / 2.0), roundf(p.y - r.size.y - 5))
		r.position.x = clampf(r.position.x, 2, W - r.size.x - 2)
		r.position.y = maxf(r.position.y, 2)
		for q in puestos:   # si tapa a otro globo, sube
			var o: Rect2 = q
			if r.intersects(o.grow(1)):
				r.position.y = o.position.y - r.size.y - 2
		puestos.append(r)
		var tt: float = c.t
		var al := minf(1.0, tt * 8.0) * minf(1.0, (float(c.dur) - tt) * 4.0)
		var pop := 1.0 - maxf(0.0, 0.12 - tt) * 8.0
		var rr := Rect2(r.position + Vector2(0, pop * 0.0 + (1.0 - pop) * 3.0), r.size)
		var ink := Color(INK, al)
		var pap := Color(PAPER, 0.96 * al)
		draw_rect(rr, ink)
		draw_rect(rr.grow(-1), pap)
		var cx := clampf(roundf(p.x), rr.position.x + 4, rr.end.x - 5)
		if rr.end.y <= p.y:   # colita hacia quien habla
			draw_colored_polygon(PackedVector2Array([Vector2(cx - 3, rr.end.y - 1), Vector2(cx + 3, rr.end.y - 1), Vector2(cx, rr.end.y + 4)]), ink)
			draw_colored_polygon(PackedVector2Array([Vector2(cx - 2, rr.end.y - 1), Vector2(cx + 2, rr.end.y - 1), Vector2(cx, rr.end.y + 2)]), pap)
		for i in lineas.size():
			BitFont.draw(self, lineas[i], rr.position + Vector2(5, 3 + i * 10), Color(INK, al))

func _box(r: Rect2, fill := PAPER) -> void:
	draw_rect(r, INK)
	draw_rect(r.grow(-1), Color("#5a4a6a"))
	draw_rect(r.grow(-2), fill)
	draw_rect(Rect2(r.position + Vector2(2, r.size.y - 4), Vector2(r.size.x - 4, 2)), fill.darkened(0.12))

func _draw() -> void:
	# clima: tinte del amanecer/atardecer, velo gris de lluvia, gotas y relámpagos
	if tinte.a > 0.01:
		draw_rect(Rect2(0, 0, W, H), tinte)
	if lluvia > 0:
		draw_rect(Rect2(0, 0, W, H), Color(0.25, 0.31, 0.41, 0.22 if tormenta else 0.12))
		for d in _gotas:
			draw_line(Vector2(d[0], d[1]), Vector2(d[0] - d[3] * 0.25, d[1] + d[3]), Color(0.75, 0.85, 1.0, 0.55), 1.0)
		for sp in _salpicas:
			var r: float = 1.0 + sp[2] * 10.0
			draw_arc(Vector2(sp[0], sp[1]), r, PI, TAU, 6, Color(0.8, 0.9, 1.0, 0.5 * (1.0 - sp[2] / 0.25)), 1.0)
	if _relampago > 0.0:
		draw_rect(Rect2(0, 0, W, H), Color(1, 1, 1, _relampago * 1.6))
	_dibujar_charlas()
	if reloj != "" and bars < 0.1 and not dlg_on:
		var rw := BitFont.width(reloj) + 10
		draw_rect(Rect2(6, 18, rw, 15), Color(0.08, 0.06, 0.12, 0.55))
		BitFont.draw(self, reloj, Vector2(11, 21), Color("#f4ecd8"))
	# franjas de cine
	if bars > 0.0:
		var bh := roundf(bars * 26.0)
		draw_rect(Rect2(0, 0, W, bh), Color.BLACK)
		draw_rect(Rect2(0, H - bh, W, bh), Color.BLACK)
	# barras de vida
	if hp_on > 0.0:
		for side in hp:
			var h: Dictionary = hp[side]
			var left: bool = side == "izq"
			var x := 10.0 if left else W - 10.0 - 150.0
			var y := 34.0 if bars > 0.5 else 10.0
			var off := (1.0 - hp_on) * (-170.0 if left else 170.0)
			var con_syn: bool = h.get("syn", -1.0) >= 0.0
			var r := Rect2(x + off, y, 150, 36 if con_syn else 30)
			_box(r, Color("#fbf6ea"))
			BitFont.draw(self, h.name, r.position + Vector2(6, 5), INK)
			var lv := "Nv. %d" % h.lv
			BitFont.draw(self, lv, r.position + Vector2(r.size.x - 6 - BitFont.width(lv), 5), Color("#6a5a7a"))
			var bx := Rect2(r.position + Vector2(6, 17), Vector2(138, 7))
			draw_rect(bx, INK)
			draw_rect(bx.grow(-1), Color("#4a3a4a"))
			var k: float = h.shown / h.max
			var kk: float = h.hp / h.max
			var col := Color("#58d068") if kk > 0.5 else (Color("#f0c838") if kk > 0.2 else Color("#e84848"))
			var inner := bx.grow(-1)
			if h.shown > h.hp:
				draw_rect(Rect2(inner.position, Vector2(inner.size.x * k, inner.size.y)), Color("#f8f0f0"))
			draw_rect(Rect2(inner.position, Vector2(inner.size.x * kk, inner.size.y)), col)
			draw_rect(Rect2(inner.position, Vector2(inner.size.x * kk, 1)), col.lightened(0.35))
			draw_rect(Rect2(r.position + Vector2(r.size.x - 22, 2), Vector2(16, 3)), h.col)
			# Sinergia: una barrita dorada debajo de la vida (al llenarse, late)
			var sy: float = h.get("syn", -1.0)
			if sy >= 0.0:
				var sb := Rect2(r.position + Vector2(6, 27), Vector2(138, 4))
				draw_rect(sb.grow(1), INK)
				draw_rect(sb, Color("#3a2e44"))
				var sc := Color("#ffc850") if sy < 1.0 else Color("#ffe890").lerp(Color.WHITE, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.01))
				draw_rect(Rect2(sb.position, Vector2(sb.size.x * clampf(sy, 0.0, 1.0), sb.size.y)), sc)
	# barra de ataques (abajo, a todo el ancho)
	if moves_on > 0.0 and moves.size() > 0:
		var y := H - 4.0 - 20.0 * moves_on
		var dw := 62.0
		var cw := floorf((W - 12.0 - dw - 3.0 * 4.0) / 4.0)
		for i in moves.size():
			var mv: Dictionary = moves[i]
			_card(Rect2(6 + i * (cw + 3), roundf(y), cw, 18), mv.name, mv.key, mv.col, mv.cd, mv.max, mv.fl)
		_card(Rect2(W - 6 - dw, roundf(y), dw, 18), "Esquivar", "ESP", Color("#7a8aa8"), dodge.cd, dodge.max, dodge.fl)
	# nombre del ataque
	if move_banner.size() > 0:
		var k: float = move_banner.t
		var s: String = move_banner.s
		var w := BitFont.width(s) + 16
		var left: bool = move_banner.side == "izq"
		var slide := minf(1.0, k * 8.0) * (1.0 if k < 1.1 else (1.3 - k) / 0.2)
		var x := -w + slide * (w + 10) if left else W - slide * (w + 10)
		var r := Rect2(roundf(x), 70, w, 16)
		draw_rect(r, INK)
		draw_rect(r.grow(-1), move_banner.col)
		BitFont.draw(self, s, r.position + Vector2(8, 4), Color.WHITE, Color(0, 0, 0, 0.35))
	# diálogo
	if dlg_open > 0.0:
		var hgt := 54.0
		var r := Rect2(12, H - 12 - hgt * dlg_open, W - 24, hgt * dlg_open)
		_box(r)
		if dlg_open > 0.95:
			if dlg_name != "":
				var nw := BitFont.width(dlg_name) + 14
				var nr := Rect2(r.position + Vector2(10, -11), Vector2(nw, 14))
				draw_rect(nr, INK)
				draw_rect(nr.grow(-1), Color("#3a7a4a"))
				BitFont.draw(self, dlg_name, nr.position + Vector2(7, 3), Color.WHITE)
			var shown := dlg_text.substr(0, int(dlg_shown))
			var lines := _wrap(dlg_text, int(r.size.x) - 28)
			var used := 0
			for i in lines.size():
				var ln: String = lines[i]
				var part := shown.substr(used, ln.length())
				BitFont.draw(self, part, r.position + Vector2(14, 12 + i * 14), INK, Color(0, 0, 0, 0.08))
				used += ln.length() + 1
			if dlg_shown >= dlg_text.length() and int(t * 3.0) % 2 == 0 and opciones.is_empty():
				BitFont.draw(self, "▼", r.position + r.size - Vector2(18, 14), INK)
			# opciones: una columna sobre el centro del diálogo (en la esquina derecha quedaban debajo
			# de los botones A y B del celular, y en la izquierda está la palanca)
			_op_rects = []
			var ow := 0
			for o in opciones:
				ow = maxi(ow, BitFont.width(o))
			ow += 30
			for i in opciones.size():
				var orr := Rect2(r.position.x + r.size.x * 0.5 - ow * 0.5, r.position.y - 6 - (opciones.size() - i) * 22, ow, 20)
				_op_rects.append(orr)
				_box(orr, Color("#fff8d8") if i == op_sel else PAPER)
				if i == op_sel:
					BitFont.draw(self, "▶", orr.position + Vector2(6, 5), Color("#c84a3a"))
				BitFont.draw(self, opciones[i], orr.position + Vector2(18, 5), INK)
	# texto grande (¡COMBATE!)
	if big.size() > 0:
		var k: float = big.t / big.dur
		var sc := 3.0 if k > 0.12 else lerpf(6.0, 3.0, k / 0.12)
		var a := 1.0 if k < 0.8 else (1.0 - k) / 0.2
		var s: String = big.s
		sc = minf(sc, (W - 16.0) / maxf(1.0, BitFont.width(s)))   # los textos largos se achican para caber
		var w := BitFont.width(s) * sc
		var y := 108.0
		draw_rect(Rect2(0, y - 12, W, 52), Color(0, 0, 0, 0.55 * a))
		draw_set_transform(Vector2(W / 2.0 - w / 2.0, y), 0.0, Vector2(sc, sc))
		var c: Color = big.col
		c.a = a
		BitFont.draw(self, s, Vector2(1.0 / sc, 1.0 / sc) * 2.0, Color(0.1, 0.05, 0.1, a * 0.8), null, null)
		BitFont.draw(self, s, Vector2.ZERO, c, null, Color(0.1, 0.05, 0.1, a), 1.0 / sc)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if big.sub != "":
			var sw := BitFont.width(big.sub)
			BitFont.draw(self, big.sub, Vector2(W / 2.0 - sw / 2.0, y + 28), Color(1, 1, 1, a), Color(0, 0, 0, a))
	# tarjeta de título
	if title.size() > 0:
		var a: float = clampf(title.t / 0.6, 0.0, 1.0) * clampf((title.dur - title.t) / 0.6, 0.0, 1.0)
		var lines: Array = title.lines
		var y0 := 110.0 - lines.size() * 9
		draw_rect(Rect2(0, y0 - 14, W, lines.size() * 20 + 22), Color(0.05, 0.04, 0.08, 0.6 * a))
		for i in lines.size():
			var s: String = lines[i]
			var sc := 2.0 if i == 0 else 1.0
			var w := BitFont.width(s) * sc
			draw_set_transform(Vector2(W / 2.0 - w / 2.0, y0 + i * 20 + (0 if i == 0 else 6)), 0.0, Vector2(sc, sc))
			BitFont.draw(self, s, Vector2.ZERO, Color(1, 0.97, 0.88, a) if i == 0 else Color(0.85, 0.9, 1, a), null, Color(0.1, 0.06, 0.12, a))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if flash_c.a > 0.0:
		draw_rect(Rect2(0, 0, W, H), flash_c)
	if fade_a >= 0.999:
		draw_rect(Rect2(-8, -8, W + 16, H + 16), Color("#08060e"))
	elif fade_a > 0.0:   # barrido de rombos en diagonal, como el original (polish.js), no un fundido plano
		var S := 16.0
		var cols := int(ceil(W / S)) + 1
		var rows := int(ceil(H / S)) + 1
		var col := Color("#08060e")
		for jy in rows:
			for ix in cols:
				var d := (float(ix) / cols) * 0.55 + (float(jy) / rows) * 0.45
				var r := clampf((fade_a * 1.6 - d * 0.6) * 1.25, 0.0, 1.0) * S * 1.05
				if r < 0.6:
					continue
				var c := Vector2(ix * S, jy * S)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)
