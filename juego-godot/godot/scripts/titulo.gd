class_name Titulo
extends Menu
## Pantalla de título (versión web): el mapa de la región de fondo, moviéndose despacio, el logo
## y los tres iniciales. Con la misma letra y los mismos paneles que los menús del juego.
## inicio.gd le pasa qué hacer con cada botón (acciones).

var acciones := {}            # continuar, nueva(k), galeria, desfile, recorrido, laboratorio, calidad(q)
var resumen := ""             # «Parker Nv 8 · Tu casa» si hay partida guardada
var calidad := "alta"
var _elige := false           # mostrando los tres iniciales para una partida nueva
var _extra := false           # mostrando las herramientas de prueba
var _motas: Array = []

const INI := [["tofu", "Tofu"], ["buppa", "Buppa"], ["parker", "Parker"]]

func _ready() -> void:
	Menu._cargar()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for i in 34:
		_motas.append([Vector2(r.randf() * 426, r.randf() * 240), r.randf_range(2.0, 7.0), r.randf() * TAU])
	_elige = OS.get_environment("TITULO") == "elige"   # para revisar con capturas
	_extra = OS.get_environment("TITULO") == "mas"
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.5)

func _blip(_vol := -9.0) -> void:
	pass

func _input(ev: InputEvent) -> void:
	if not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	if ev.keycode in [KEY_ESCAPE, KEY_BACKSPACE, KEY_X]:
		_elige = false
		_extra = false
	elif ev.keycode in [KEY_ENTER, KEY_SPACE, KEY_Z] and resumen != "" and not _elige:
		_hacer("continuar")

func _hacer(k: String, arg = null) -> void:
	if acciones.has(k):
		if arg == null:
			acciones[k].call()
		else:
			acciones[k].call(arg)

func _draw() -> void:
	_marco()
	_zonas.clear()
	_ox = 0.0
	Z(0, 0, 426, 240, func(): pass)
	_fondo()
	_logo()
	if _elige:
		_iniciales()
	elif _extra:
		_herramientas()
	else:
		_principal()
	T("Prueba 8 · estilo pintado", 6, 231, Color(1, 1, 1, 0.45))
	T("Pon el celular de lado", 420, 231, Color(1, 1, 1, 0.45), 2)

## el mapa de la región, grande y tenue, que se desliza despacio; motas de luz que suben
func _fondo() -> void:
	R(0, 0, 426, 240, "#0a0c18")
	var m := tex("mapa_region")
	if m:
		var z := 1.9   # más grande que la pantalla, para que cubra también celulares alargados
		var ox := -130.0 - sin(_t * 0.05) * 50.0
		var oy := -60.0 - cos(_t * 0.04) * 25.0
		I(m, ox, oy, 426 * z, 240 * z, Color(0.55, 0.6, 0.78))
	# oscurece arriba y abajo para que se lean el logo y los botones
	for i in 12:
		var a := 0.62 * (1.0 - i / 12.0)
		R(0, i * 4, 426, 4, Color(0.04, 0.03, 0.1, a))
		R(0, 240 - (i + 1) * 5, 426, 5, Color(0.04, 0.03, 0.1, a + 0.1))
	for mo in _motas:
		var p: Vector2 = mo[0]
		var y := fposmod(p.y - _t * mo[1], 250.0) - 5.0
		var x := p.x + sin(_t * 0.7 + mo[2]) * 4.0
		var a := 0.35 + 0.35 * sin(_t * 2.0 + mo[2])
		R(roundf(x), roundf(y), 1, 1, Color(1, 0.9, 0.6, a))

## «ÁNIMA» grande con borde y brillo que pasa; «REGIÓN ALBA» debajo
func _logo() -> void:
	var y := 19.0 + sin(_t * 1.2) * 1.5
	var esc := 4.0
	var s := "ÁNIMA"
	var w := ancho(s) * esc
	var x := 213.0 - w / 2.0
	draw_set_transform(_off, 0.0, Vector2(esc, esc))
	var bx := x / esc
	var by := y / esc
	for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(0, 2), Vector2(1, 2)]:
		T(s, bx + o.x / esc * 1.5, by + o.y / esc * 1.5, "#1a1030")
	T(s, bx, by, "#ffd870")
	# brillo que recorre las letras
	var fase := fmod(_t * 0.35, 1.6)
	if fase < 1.0:
		T(s, bx, by - 0.25, Color(1, 1, 0.9, 0.35 * sin(fase * PI)))
	draw_set_transform(_off, 0.0, Vector2.ONE)
	var sub := "REGIÓN ALBA"
	var ys := y + 40.0
	R(213 - 60, ys + 3, 30, 1, Color("#ffd870", 0.6))
	R(213 + 30, ys + 3, 30, 1, Color("#ffd870", 0.6))
	T(sub, 213, ys, "#f4ecff", 1, "#1a1030")

func _principal() -> void:
	# los tres iniciales, saludando sobre una lomita
	var base := 150.0
	I(Constelacion.glow(), 213 - 100, base - 18, 200, 36, Color(0.02, 0.02, 0.06, 0.55))
	for i in 3:
		var k: String = INI[i][0]
		var x := 213.0 + (i - 1) * 46.0
		var b := base + (6.0 if i != 1 else 0.0)
		I(Constelacion.glow(), x - 14, b - 10, 28, 9, Color(0, 0, 0, 0.5))
		D(cuadro(k, 6.0 + i), x, b + roundf(sin(_t * 2.2 + i * 1.3)), 42 + (4 if i == 1 else 0))
	var yb := 168.0
	if resumen != "":
		var pul := 0.5 + 0.5 * sin(_t * 3.0)
		caja(103, yb - 1, 220, 24, "dark")
		R(104, yb, 218, 1, Color(1, 0.85, 0.4, 0.4 + 0.4 * pul))
		T("CONTINUAR", 213, yb + 4, "#ffe08a", 1)
		T(resumen, 213, yb + 13, "#c8c0e0", 1)
		Z(103, yb - 1, 220, 24, func(): _hacer("continuar"))
		yb += 28
	boton("PARTIDA NUEVA", 103, yb, 106, 20, func(): _elige = true)
	boton("CALIDAD: " + calidad.to_upper(), 217, yb, 106, 20, func():
		calidad = {"alta": "media", "media": "baja", "baja": "alta"}[calidad]
		_hacer("calidad", calidad))
	boton("MÁS", 373, 6, 46, 16, func(): _extra = true)
	# prueba de estilo: se compara el pintado con el pixel art (solo Villa Musgo y Ruta 1)
	boton("ESTILO: " + Config.estilo.to_upper(), 7, 6, 96, 16, func():
		Config.estilo = "pixel" if Config.estilo == "pintado" else "pintado")

func _iniciales() -> void:
	caja(63, 74, 300, 20, "dark")
	T("Elige tu primera ánima", 213, 80, "#ffe8a0", 1)
	if resumen != "":
		T("(empieza otra partida: reemplaza la guardada)", 213, 98, "#ffb0a0", 1, "#1a1030")
	for i in 3:
		var k: String = INI[i][0]
		var x := 78.0 + i * 92.0
		var y := 108.0
		var tipo: String = Jugar.ANIMA[k][1][0]
		var tc := Color(Jugar.TIPO_COL.get(tipo, "#9c9484"))
		caja(x, y, 86, 96, "light")
		R(x + 4, y + 4, 78, 58, tc.lerp(Color("#fffcf2"), 0.7))
		C(x + 43, y + 50, 16, Color(tc, 0.25))
		D(cuadro(k, 7.0), x + 43, y + 58 + roundf(sin(_t * 2.5 + i)), 48)
		T(INI[i][1], x + 43, y + 66, "#2a2236", 1)
		R(x + 20, y + 78, 46, 9, "#1c1824")
		R(x + 21, y + 79, 44, 7, tc)
		T(String(TIPOS.get(tipo, [tipo, tipo])[0]).to_upper(), x + 43, y + 79, "#ffffff", 1)
		var kk := k
		Z(x, y, 86, 96, func(): _hacer("nueva", kk))
	boton("VOLVER", 180, 212, 66, 18, func(): _elige = false)

func _herramientas() -> void:
	caja(93, 74, 240, 136, "dark")
	T("Herramientas de prueba", 213, 80, "#ffe8a0", 1)
	var it := [["Galería de ataques", "galeria"], ["Desfile de ánimas", "desfile"],
		["Recorrido de prueba (FPS)", "recorrido"], ["Laboratorio de tirones", "laboratorio"]]
	for i in it.size():
		var k: String = it[i][1]
		boton(it[i][0], 113, 94 + i * 24, 200, 20, func(): _hacer(k))
	T("Calidad baja: para celulares de gama media", 213, 192, "#8a82b0", 1)
	boton("VOLVER", 180, 214, 66, 18, func(): _extra = false)
