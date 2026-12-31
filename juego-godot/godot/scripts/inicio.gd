extends Control
## Pantalla de inicio de la versión web: el navegador solo deja sonar el audio después de un toque,
## y aquí se elige la calidad para medir el rendimiento del celular.

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Color(0.06, 0.08, 0.13)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 30)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(v)
	v.add_child(_t("ÁNIMA · REGIÓN ALBA", 72, Color(1, 0.86, 0.5)))
	v.add_child(_t("Prueba 5i · ataques nuevos y prueba de rendimiento", 38, Color(0.85, 0.9, 1)))
	v.add_child(_t("Pon el celular de lado y elige una calidad para empezar.\nArriba a la izquierda verás los FPS; al final, un resumen.", 30, Color(0.75, 0.78, 0.85)))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 40)
	v.add_child(h)
	for c in [["Calidad alta", "alta"], ["Calidad media", "media"]]:
		var b := Medidor._boton(c[0])
		b.custom_minimum_size = Vector2(460, 130)
		b.add_theme_font_size_override("font_size", 42)
		var q: String = c[1]
		b.pressed.connect(func(): _empezar(q))
		h.add_child(b)
	var lab := Medidor._boton("Laboratorio de tirones (prueba cada parte por separado, en calidad alta)")
	lab.custom_minimum_size = Vector2(960, 100)
	lab.add_theme_font_size_override("font_size", 32)
	lab.pressed.connect(func():
		Config.laboratorio = true
		_empezar("alta"))
	var h2 := HBoxContainer.new()
	h2.alignment = BoxContainer.ALIGNMENT_CENTER
	h2.add_child(lab)
	v.add_child(h2)
	v.add_child(_t("Alta: igual que el video (1920×1080).  Media: el 3D un poco menos nítido y sombras más simples, para equipos más lentos.", 24, Color(0.6, 0.64, 0.72)))

func _empezar(q: String) -> void:
	print("inicio: calidad ", q)
	Config.calidad = q
	Config.iniciado = true
	get_tree().change_scene_to_file("res://escenas/main.tscn")

func _t(s: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l
