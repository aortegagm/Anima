extends Control
## Pantalla de inicio de la versión web: el navegador solo deja sonar el audio después de un toque.
## Prueba 7: se elige qué ver (jugar, galería de ataques, desfile de ánimas, video) y la calidad.

var _cal_botones := {}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Color(0.06, 0.08, 0.13)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 26)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(v)
	v.add_child(_t("ÁNIMA · REGIÓN ALBA", 70, Color(1, 0.86, 0.5)))
	v.add_child(_t("Prueba 7 · toda la región: historia, grietas y alfas, botín, misiones, taller, quimeras, día y noche", 34, Color(0.85, 0.9, 1)))
	var res := Partida.resumen()
	if res != "":
		var hc := _fila(v)
		var bc := _boton("Continuar  ·  " + res, Vector2(1100, 120), 40)
		bc.modulate = Color(1, 0.92, 0.6)
		bc.pressed.connect(func():
			var d := Partida.cargar()
			Config.continuar = true
			Config.mapa = d.get("mapa", "villa_musgo")
			Config.llegada = null
			_empezar("jugar"))
		hc.add_child(bc)
	v.add_child(_t("Pon el celular de lado. Para una partida nueva, elige tu ánima" + (" (reemplaza la guardada):" if res != "" else ":"), 28, Color(0.75, 0.78, 0.85)))
	var h := _fila(v)
	for c in [["Jugar con Tofu", "tofu"], ["Jugar con Buppa", "buppa"], ["Jugar con Parker", "parker"]]:
		var b := _boton(c[0], Vector2(520, 120), 40)
		var k: String = c[1]
		b.pressed.connect(func():
			Config.inicial = k
			Config.continuar = false
			Config.mapa = "casa_jugador"   # como en el juego: empiezas en tu casa
			Config.llegada = null
			_empezar("jugar"))
		h.add_child(b)
	var h2 := _fila(v)
	for c in [["Galería de ataques", "galeria"], ["Desfile de ánimas", "desfile"], ["Recorrido de prueba (FPS)", "recorrido"]]:
		var b := _boton(c[0], Vector2(520, 96), 34)
		var modo: String = c[1]
		if modo == "recorrido":   # recorre solo todas las mecánicas y al final muestra los FPS de cada parte
			b.pressed.connect(func():
				print("inicio: recorrido de prueba, calidad ", Config.calidad)
				Medidor.empezar_recorrido(get_tree()))
		else:
			b.pressed.connect(func(): _empezar(modo))
		h2.add_child(b)
	var h3 := _fila(v)
	h3.add_child(_t("Calidad:", 30, Color(0.75, 0.78, 0.85)))
	for c in [["Alta", "alta"], ["Media", "media"], ["Baja", "baja"]]:
		var b := _boton(c[0], Vector2(220, 80), 30)
		var q: String = c[1]
		b.pressed.connect(func(): _calidad(q))
		_cal_botones[q] = b
		h3.add_child(b)
	var lab := _boton("Laboratorio de tirones", Vector2(380, 80), 26)
	lab.pressed.connect(func():
		Config.laboratorio = true
		_empezar("video"))
	h3.add_child(lab)
	v.add_child(_t("Alta: igual que el video.  Media: el 3D un poco menos nítido.  Baja: para celulares de gama media.  Arriba a la izquierda verás los FPS.", 22, Color(0.6, 0.64, 0.72)))
	_calidad(Config.calidad)

func _calidad(q: String) -> void:
	Config.calidad = q
	for k in _cal_botones:
		_cal_botones[k].modulate = Color(1, 0.9, 0.55) if k == q else Color(0.7, 0.7, 0.75)

func _fila(v: VBoxContainer) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 30)
	v.add_child(h)
	return h

func _boton(s: String, sz: Vector2, fs: int) -> Button:
	var b := Medidor._boton(s)
	b.custom_minimum_size = sz
	b.add_theme_font_size_override("font_size", fs)
	return b

func _empezar(modo: String) -> void:
	print("inicio: modo ", modo, " calidad ", Config.calidad)
	Config.modo = modo
	Config.iniciado = true
	get_tree().change_scene_to_file("res://escenas/main.tscn")

func _t(s: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l
