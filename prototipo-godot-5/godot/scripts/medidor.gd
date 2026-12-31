class_name Medidor
extends Control
## Medidor de rendimiento: FPS en la esquina y, al final, un resumen (promedio, peores momentos).

var tiempos: PackedFloat32Array = []
var ultimo := 0
var lbl: Label
var acum := 0.0
var cuadros := 0
var midiendo := true
var fase := "pueblo"          # main.gd la cambia a "combate"
var evento := "inicio":       # lo último que pasó (lo anota main.gd), para saber qué causa cada tirón
	set(v):
		evento = v
		evento_us = Time.get_ticks_usec()
var evento_us := 0
var por_fase := {}            # fase -> [suma de ms, cuadros]
var tirones_lista: Array = [] # {ms, fase, evento, t}
var t0 := 0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl = Label.new()
	lbl.position = Vector2(18, 14)
	lbl.add_theme_font_size_override("font_size", 30)
	lbl.add_theme_color_override("font_color", Color(1, 1, 0.75))
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	lbl.add_theme_constant_override("outline_size", 8)
	add_child(lbl)
	ultimo = Time.get_ticks_usec()
	t0 = ultimo

var _perfil := OS.get_environment("PERFIL") != ""
var _dibujos := OS.get_environment("DIBUJOS") != ""
var _dib_t := 0.0

func _process(_dt: float) -> void:
	var ahora := Time.get_ticks_usec()
	if _dibujos and (ahora - t0) / 1e6 > _dib_t:
		_dib_t += 4.0
		print("DIBUJOS t=%.0f llamadas=%d objetos=%d fase=%s" % [(ahora - t0) / 1e6, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), fase])
	var d := (ahora - ultimo) / 1000.0   # milisegundos reales de este cuadro
	ultimo = ahora
	if _perfil and tiempos.size() > 60:
		var ult: Array = tiempos.slice(-60)
		ult.sort()
		var med: float = ult[30]
		if d > med * 2.2 and d > med + 6.0:
			print("PERFIL t=%.2f %.1f ms (normal %.1f) proceso %.1f ms fase=%s tras %s" % [(ahora - t0) / 1e6, d, med, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, fase, evento])
	if midiendo and d < 1000.0:
		tiempos.append(d)
		if tiempos.size() > 30:
			var pf: Array = por_fase.get(fase, [0.0, 0])
			por_fase[fase] = [pf[0] + d, pf[1] + 1]
			if d > 70.0:
				tirones_lista.append({"ms": d, "fase": fase, "evento": evento, "t": (ahora - t0) / 1e6, "tras": (ahora - evento_us) / 1000.0 - d})
	acum += d
	cuadros += 1
	if acum >= 500.0:
		lbl.text = "%d FPS · calidad %s" % [roundi(cuadros * 1000.0 / acum), Config.calidad]
		acum = 0.0
		cuadros = 0

func resumen() -> Dictionary:
	var t := tiempos.duplicate()
	if t.size() > 30:
		t = t.slice(30)    # se descarta el arranque
	if t.is_empty():
		return {}
	var total := 0.0
	for x in t:
		total += x
	var orden := t.duplicate()
	orden.sort()
	var n := orden.size()
	var peor1 := 0.0
	var k := maxi(1, n / 100)
	for i in k:
		peor1 += orden[n - 1 - i]
	peor1 /= k
	var lentos := 0
	var tirones := 0
	for x in t:
		if x > 33.4:
			lentos += 1
		if x > 70.0:
			tirones += 1
	return {"prom": 1000.0 * n / total, "peor1": 1000.0 / peor1, "lentos": 100.0 * lentos / n, "tirones": tirones, "cuadros": n}

## Muestra el resumen con botones para repetir o cambiar la calidad.
func mostrar_resumen() -> void:
	midiendo = false
	var r := resumen()
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.14, 0.92)
	sb.set_corner_radius_all(24)
	sb.set_content_margin_all(40)
	sb.border_color = Color(1, 0.85, 0.5)
	sb.set_border_width_all(3)
	panel.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	panel.add_child(v)
	var titulo := _texto("Rendimiento en este equipo", 46, Color(1, 0.88, 0.55))
	v.add_child(titulo)
	if r.is_empty():
		v.add_child(_texto("No hubo cuadros suficientes para medir.", 32))
	else:
		v.add_child(_texto("Promedio: %d FPS" % roundi(r.prom), 38))
		v.add_child(_texto("En los peores momentos: %d FPS" % roundi(r.peor1), 38))
		v.add_child(_texto("Cuadros lentos (bajo 30 FPS): %d %%" % roundi(r.lentos), 38))
		v.add_child(_texto("Tirones (pausas notorias): %d" % r.tirones, 38))
		var fases := []
		for f in por_fase:
			fases.append("%s %d FPS" % [f, roundi(1000.0 * por_fase[f][1] / por_fase[f][0])])
		v.add_child(_texto("Por parte: " + " · ".join(fases), 30, Color(0.8, 0.85, 0.95)))
		var peores := tirones_lista.duplicate()
		peores.sort_custom(func(a, b): return a.ms > b.ms)
		var txt := []
		for x in peores.slice(0, 3):
			txt.append("%.0f ms en %s (s %.0f, %.0f ms después de %s)" % [x.ms, x.fase, x.t, maxf(x.tras, 0.0), x.evento])
		if txt:
			v.add_child(_texto("Peores tirones:\n" + "\n".join(txt), 24, Color(0.7, 0.74, 0.82)))
		v.add_child(_texto("Calidad: %s" % Config.calidad, 32, Color(0.8, 0.85, 0.95)))
		var nota := "Va fluido." if r.prom >= 50 else ("Se puede jugar, con algo de tirones." if r.prom >= 28 else "Va lento en este equipo.")
		v.add_child(_texto(nota, 34, Color(0.7, 1, 0.7) if r.prom >= 50 else Color(1, 0.8, 0.5)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	var b1 := _boton("Ver de nuevo")
	b1.pressed.connect(func(): get_tree().reload_current_scene())
	h.add_child(b1)
	var b2 := _boton("Cambiar calidad")
	b2.pressed.connect(func(): Config.iniciado = false; get_tree().change_scene_to_file("res://escenas/inicio.tscn"))
	h.add_child(b2)
	add_child(panel)
	mouse_filter = Control.MOUSE_FILTER_STOP
	panel.reset_size()
	panel.position = (Vector2(1920, 1080) - panel.size) * 0.5

func _texto(s: String, size: int, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

static func _boton(s: String) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size = Vector2(380, 96)
	b.add_theme_font_size_override("font_size", 34)
	return b
