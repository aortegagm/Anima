class_name Controles
extends Control
## Controles táctiles y de teclado para la parte jugable.
## - Joystick a la izquierda: aparece donde apoyas el pulgar.
## - Botones a la derecha: en el mundo, «Hablar»; en el combate, los 3 ataques y «Esquivar».
## Teclado: WASD o flechas para moverse, E o Enter para hablar, J K L I (o 1-4) para atacar
## y Espacio para esquivar.

signal boton(nombre: String)

var dir := Vector2.ZERO          # hacia dónde empuja el jugador (largo 0..1)
var modo := "mundo"              # "mundo", "combate" o "nada"
var ataques: Array = []          # [{nombre, col, cd, max}] lo llena jugar.gd
var esquiva := {"cd": 0.0, "max": 1.0}
var hablar_visible := false
var puede_atrapar := false      # combate contra un ánima salvaje y quedan esferas
var sinergia := 0.0              # 0..1: cuando se llena aparecen «Arte» y «Dúo» (como el original)
var puede_duo := false           # hay otra ánima sana en el equipo y quedan usos
var puede_huir := false          # solo contra salvajes
var carga_i := -1                # ataque que se está cargando (mantener apretado)
var carga_k := 0.0               # 0..1 cuánto lleva cargado
var esferas := 0                 # en modo captura: cuántas quedan
var fauna := false               # en el mapa hay ánimas salvajes a la vista: sigilo, esfera y cebo
var sigilo := false
var cebos := 0
var bot := false                 # jugador automático (para grabar el video): no lee el teclado
var corriendo := false           # B apretado (o Mayús / X): corre
var correr_bot := false          # el jugador automático corre
var _toque_ms := 0               # último toque: el clic que el navegador inventa después se ignora

var _joy_id := -1
var _joy_c := Vector2.ZERO
var _joy_p := Vector2.ZERO
var _toques := {}                # id -> nombre del botón apretado
const R_JOY := 120.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _botones() -> Array:
	# [nombre, centro, radio, texto, color, recarga 0..1]
	var out := []
	var vs := get_viewport_rect().size   # los botones van pegados a los bordes, sea cual sea el ancho
	var W := vs.x
	var H := vs.y
	if modo == "mundo":
		out.append(["menu", Vector2(W - 120, 120), 62.0, "Menú", Color(0.8, 0.85, 1.0), 0.0])
		# A y B como en el juego en JavaScript: A (verde) habla, B (rojo) corre mientras lo apretás
		out.append(["a", Vector2(W - 190, H - 210), 95.0, "Hablar" if hablar_visible else "", Color(0.35, 0.75, 0.38), 0.0])
		out.append(["b", Vector2(W - 410, H - 140), 72.0, "Correr", Color(0.88, 0.38, 0.38), 0.0])
		if fauna:
			out.append(["sigilo", Vector2(W - 120, 290), 52.0, "Sigilo", Color(0.55, 0.9, 0.6) if sigilo else Color(0.55, 0.6, 0.7), 0.0])
			if esferas > 0:
				out.append(["esfera_campo", Vector2(W - 330, H - 330), 60.0, "Esfera", Color(1.0, 0.5, 0.45), 0.0])
			if cebos > 0:
				out.append(["cebo", Vector2(W - 120, 440), 48.0, "Cebo", Color(1.0, 0.55, 0.75), 0.0])
	elif modo == "dialogo":
		# más arriba: abajo está el recuadro del texto
		out.append(["a", Vector2(W - 170, H - 470), 90.0, "Seguir", Color(0.35, 0.75, 0.38), 0.0])
		out.append(["b", Vector2(W - 370, H - 420), 70.0, "Seguir", Color(0.88, 0.38, 0.38), 0.0])
	elif modo == "captura":   # mueves al entrenador; mantén «Lanzar» para apuntar y suelta para tirar
		out.append(["lanzar", Vector2(W - 200, H - 190), 92.0, "Lanzar (%d)" % esferas, Color(1.0, 0.5, 0.45), 0.0])
		out.append(["volver", Vector2(W - 420, H - 130), 66.0, "Volver", Color(0.75, 0.85, 1.0), 0.0])
	elif modo == "combate":
		# 3 ataques en arco alrededor del pulgar y Esquivar grande, aparte
		var pos := [Vector2(W - 200, H - 200), Vector2(W - 430, H - 150), Vector2(W - 300, H - 400)]
		for i in mini(3, ataques.size()):
			var a: Dictionary = ataques[i]
			out.append(["atq%d" % i, pos[i], 88.0 if i == 0 else 76.0, a.nombre, a.col, a.cd / maxf(a.max, 0.01)])
		out.append(["esquivar", Vector2(W - 640, H - 130), 74.0, "Esquivar", Color(0.75, 0.85, 1.0), esquiva.cd / maxf(esquiva.max, 0.01)])
		if puede_atrapar:
			out.append(["atrapar", Vector2(W - 600, H - 290), 62.0, "Atrapar", Color(1.0, 0.5, 0.45), 0.0])
		# la Sinergia se llena con el tiempo y al pelear: entonces puedes desatar el Arte Ánima o llamar al Dúo
		out.append(["arte", Vector2(W - 560, H - 470), 64.0, "Arte", Color(1.0, 0.78, 0.3), 1.0 - sinergia])
		if puede_duo:
			out.append(["duo", Vector2(W - 375, H - 545), 58.0, "Dúo", Color(0.45, 0.85, 1.0), 1.0 - sinergia])
		if puede_huir:
			out.append(["huir", Vector2(W - 100, 250), 50.0, "Huir", Color(0.72, 0.74, 0.8), 0.0])
	return out

var tocar_en := Callable()   # la pregunta con opciones del diálogo (ui.gd)

func _input(ev: InputEvent) -> void:
	if modo == "nada":
		return
	if ev is InputEventScreenTouch:
		var p: Vector2 = ev.position
		_toque_ms = Time.get_ticks_msec()
		if ev.pressed:
			for b in _botones():
				if p.distance_to(b[1]) < b[2] * 1.15:
					_toques[ev.index] = b[0]
					boton.emit(b[0])
					get_viewport().set_input_as_handled()
					return
			if modo == "dialogo":   # en un diálogo, tocar en cualquier parte también pasa el texto
				if not (tocar_en.is_valid() and tocar_en.call(p)):
					boton.emit("a")
				get_viewport().set_input_as_handled()
				return
			if p.x < get_viewport_rect().size.x * 0.5 and _joy_id < 0:
				_joy_id = ev.index
				_joy_c = p
				_joy_p = p
				get_viewport().set_input_as_handled()
		else:
			var solto: String = _toques.get(ev.index, "")
			_toques.erase(ev.index)
			if solto.begins_with("atq") or solto == "lanzar" or solto == "esfera_campo":   # soltar el ataque: sale (cargado si lo mantuviste)
				boton.emit(solto + "_fin")
			if ev.index == _joy_id:
				_joy_id = -1
				dir = Vector2.ZERO
	elif ev is InputEventScreenDrag:
		if ev.index == _joy_id:
			_joy_p = ev.position
			var d: Vector2 = _joy_p - _joy_c
			if d.length() > R_JOY:
				_joy_c = _joy_p - d.normalized() * R_JOY   # la base sigue al dedo si se aleja
				d = _joy_p - _joy_c
			dir = d / R_JOY
			if dir.length() < 0.18:
				dir = Vector2.ZERO
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and modo == "dialogo":
		if Time.get_ticks_msec() - _toque_ms > 600:   # con el mouse (en el celular ya llegó el toque)
			if not (tocar_en.is_valid() and tocar_en.call(ev.position)):
				boton.emit("a")
	elif ev is InputEventKey and modo == "mundo" and not ev.echo and ev.keycode == KEY_F:
		boton.emit("esfera_campo" if ev.pressed else "esfera_campo_fin")
	elif ev is InputEventKey and ev.pressed and not ev.echo and modo == "mundo" and ev.keycode in [KEY_C, KEY_V]:
		boton.emit("sigilo" if ev.keycode == KEY_C else "cebo")
	elif ev is InputEventKey and not ev.pressed and modo == "captura":
		if ev.keycode == KEY_SPACE or ev.keycode == KEY_J:
			boton.emit("lanzar_fin")
	elif ev is InputEventKey and ev.pressed and not ev.echo and modo == "captura":
		match ev.keycode:
			KEY_SPACE, KEY_J:
				boton.emit("lanzar")
			KEY_C, KEY_Q, KEY_X, KEY_ESCAPE:
				boton.emit("volver")
	elif ev is InputEventKey and not ev.pressed and modo == "combate":
		var suelta := {KEY_J: 0, KEY_1: 0, KEY_K: 1, KEY_2: 1, KEY_L: 2, KEY_3: 2, KEY_I: 3, KEY_4: 3}
		if suelta.has(ev.keycode):
			boton.emit("atq%d_fin" % suelta[ev.keycode])
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_E, KEY_ENTER, KEY_Z:
				boton.emit("a")
			KEY_X:
				boton.emit("b")
			KEY_ESCAPE, KEY_M, KEY_TAB:
				boton.emit("menu")
			KEY_C, KEY_Q:
				boton.emit("atrapar")
			KEY_U, KEY_5:
				boton.emit("arte")
			KEY_O, KEY_6:
				boton.emit("duo")
			KEY_H:
				boton.emit("huir")
			KEY_J, KEY_1:
				boton.emit("atq0")
			KEY_K, KEY_2:
				boton.emit("atq1")
			KEY_L, KEY_3:
				boton.emit("atq2")
			KEY_SPACE:
				boton.emit("esquivar" if modo == "combate" else "a")

func _process(_dt: float) -> void:
	corriendo = correr_bot or not bot and ("b" in _toques.values() or Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_X))
	if _joy_id < 0 and not bot:
		var k := Vector2(
			float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
			float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
		dir = k.normalized()
	queue_redraw()

func _draw() -> void:
	if modo == "nada":
		return
	var f := ThemeDB.fallback_font
	# joystick
	if _joy_id >= 0:
		draw_circle(_joy_c, R_JOY, Color(1, 1, 1, 0.12))
		draw_arc(_joy_c, R_JOY, 0, TAU, 48, Color(1, 1, 1, 0.35), 4.0)
		draw_circle(_joy_c + dir * R_JOY, 54, Color(1, 1, 1, 0.45))
	else:
		var c := Vector2(230, 1080 - 230)
		draw_arc(c, R_JOY, 0, TAU, 48, Color(1, 1, 1, 0.18), 3.0)
		draw_string(f, c + Vector2(-110, 8), "mover", HORIZONTAL_ALIGNMENT_CENTER, 220, 28, Color(1, 1, 1, 0.3))
	for b in _botones():
		var col: Color = b[4]
		var apretado: bool = b[0] in _toques.values()
		var r: float = b[2] * (0.92 if apretado else 1.0)
		draw_circle(b[1], r, Color(0.05, 0.06, 0.1, 0.55))
		draw_circle(b[1], r - 6, Color(col.r, col.g, col.b, 0.5 if b[5] <= 0.0 else 0.22))
		if (b[0] == "arte" or b[0] == "duo") and b[5] <= 0.0:   # Sinergia llena: late y brilla
			var pl := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
			draw_circle(b[1], r + 8 + pl * 6, Color(col.r, col.g, col.b, 0.18 + 0.15 * pl))
		if carga_i >= 0 and b[0] == "atq%d" % carga_i and carga_k > 0.0:   # cargando: un anillo dorado que se llena
			draw_arc(b[1], r + 10, -PI / 2, -PI / 2 + TAU * carga_k, 48, Color(1, 0.85, 0.3, 0.95), 8.0)
			if carga_k >= 1.0:
				draw_circle(b[1], r + 4, Color(1, 0.85, 0.3, 0.25))
		if b[5] > 0.0:
			draw_arc(b[1], r - 3, -PI / 2, -PI / 2 + TAU * (1.0 - b[5]), 40, Color(1, 1, 1, 0.8), 5.0)
		else:
			draw_arc(b[1], r - 3, 0, TAU, 40, Color(1, 1, 1, 0.55), 3.0)
		var txt: String = b[3]
		if b[0] == "a" or b[0] == "b":   # letra grande y, debajo, para qué sirve ahora
			var letra: String = b[0].to_upper()
			draw_string_outline(f, b[1] + Vector2(-r, 22), letra, HORIZONTAL_ALIGNMENT_CENTER, r * 2, 64, 8, Color(0, 0, 0, 0.75))
			draw_string(f, b[1] + Vector2(-r, 22), letra, HORIZONTAL_ALIGNMENT_CENTER, r * 2, 64, Color.WHITE)
			if txt != "":
				draw_string_outline(f, b[1] + Vector2(-r - 40, r + 34), txt, HORIZONTAL_ALIGNMENT_CENTER, r * 2 + 80, 26, 6, Color(0, 0, 0, 0.8))
				draw_string(f, b[1] + Vector2(-r - 40, r + 34), txt, HORIZONTAL_ALIGNMENT_CENTER, r * 2 + 80, 26, Color(1, 1, 1, 0.9))
			continue
		# el nombre entero, nunca cortado: si no cabe en una línea va en dos, y si aún no cabe, más chico
		var ancho_max := r * 2.0 - 14.0
		var lineas: Array = [txt]
		var fs := 30
		if f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > ancho_max and txt.contains(" "):
			var cut := txt.find(" ", txt.length() / 2 - 2)
			if cut < 0:
				cut = txt.rfind(" ")
			lineas = [txt.substr(0, cut), txt.substr(cut + 1)]
		for ln in lineas:
			while fs > 18 and f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > ancho_max:
				fs -= 2
		var y0 := 10.0 - (lineas.size() - 1) * fs * 0.5
		for i in lineas.size():
			var pos: Vector2 = b[1] + Vector2(-r, y0 + i * fs)
			draw_string_outline(f, pos, lineas[i], HORIZONTAL_ALIGNMENT_CENTER, r * 2, fs, 6, Color(0, 0, 0, 0.8))
			draw_string(f, pos, lineas[i], HORIZONTAL_ALIGNMENT_CENTER, r * 2, fs, Color.WHITE)
