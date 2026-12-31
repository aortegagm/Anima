class_name Controles
extends Control
## Controles táctiles y de teclado para la parte jugable.
## - Joystick a la izquierda: aparece donde apoyas el pulgar.
## - Botones a la derecha: en el mundo, «Hablar»; en el combate, los 4 ataques y «Esquivar».
## Teclado: WASD o flechas para moverse, E o Enter para hablar, J K L I (o 1-4) para atacar
## y Espacio para esquivar.

signal boton(nombre: String)

var dir := Vector2.ZERO          # hacia dónde empuja el jugador (largo 0..1)
var modo := "mundo"              # "mundo", "combate" o "nada"
var ataques: Array = []          # [{nombre, col, cd, max}] lo llena jugar.gd
var esquiva := {"cd": 0.0, "max": 1.0}
var hablar_visible := false
var puede_atrapar := false      # combate contra un ánima salvaje y quedan esferas
var bot := false                 # jugador automático (para grabar el video): no lee el teclado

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
	var W := 1920.0
	var H := 1080.0
	if modo == "mundo":
		out.append(["menu", Vector2(W - 120, 120), 62.0, "Menú", Color(0.8, 0.85, 1.0), 0.0])
		if hablar_visible:
			out.append(["hablar", Vector2(W - 190, H - 200), 95.0, "Hablar", Color(0.95, 0.8, 0.45), 0.0])
	elif modo == "combate":
		var pos := [Vector2(W - 200, H - 190), Vector2(W - 400, H - 130), Vector2(W - 330, H - 330), Vector2(W - 150, H - 400)]
		for i in mini(4, ataques.size()):
			var a: Dictionary = ataques[i]
			out.append(["atq%d" % i, pos[i], 82.0 if i == 0 else 70.0, a.nombre, a.col, a.cd / maxf(a.max, 0.01)])
		out.append(["esquivar", Vector2(W - 560, H - 120), 62.0, "Esquivar", Color(0.75, 0.85, 1.0), esquiva.cd / maxf(esquiva.max, 0.01)])
		if puede_atrapar:
			out.append(["atrapar", Vector2(W - 600, H - 290), 62.0, "Atrapar", Color(1.0, 0.5, 0.45), 0.0])
	return out

func _input(ev: InputEvent) -> void:
	if modo == "nada":
		return
	if ev is InputEventScreenTouch:
		var p: Vector2 = ev.position
		if ev.pressed:
			for b in _botones():
				if p.distance_to(b[1]) < b[2] * 1.15:
					_toques[ev.index] = b[0]
					boton.emit(b[0])
					get_viewport().set_input_as_handled()
					return
			if p.x < 1920 * 0.5 and _joy_id < 0:
				_joy_id = ev.index
				_joy_c = p
				_joy_p = p
				get_viewport().set_input_as_handled()
		else:
			_toques.erase(ev.index)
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
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_E, KEY_ENTER:
				boton.emit("hablar")
			KEY_ESCAPE, KEY_M, KEY_TAB:
				boton.emit("menu")
			KEY_C, KEY_Q:
				boton.emit("atrapar")
			KEY_J, KEY_1:
				boton.emit("atq0")
			KEY_K, KEY_2:
				boton.emit("atq1")
			KEY_L, KEY_3:
				boton.emit("atq2")
			KEY_I, KEY_4:
				boton.emit("atq3")
			KEY_SPACE:
				boton.emit("esquivar")

func _process(_dt: float) -> void:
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
		if b[5] > 0.0:
			draw_arc(b[1], r - 3, -PI / 2, -PI / 2 + TAU * (1.0 - b[5]), 40, Color(1, 1, 1, 0.8), 5.0)
		else:
			draw_arc(b[1], r - 3, 0, TAU, 40, Color(1, 1, 1, 0.55), 3.0)
		var txt: String = b[3]
		var fs := 26 if txt.length() > 9 else 30
		draw_string_outline(f, b[1] + Vector2(-r, 10), txt, HORIZONTAL_ALIGNMENT_CENTER, r * 2, fs, 6, Color(0, 0, 0, 0.8))
		draw_string(f, b[1] + Vector2(-r, 10), txt, HORIZONTAL_ALIGNMENT_CENTER, r * 2, fs, Color.WHITE)
