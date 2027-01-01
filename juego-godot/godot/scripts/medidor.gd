class_name Medidor
extends Control
## Medidor de rendimiento: FPS en la esquina y, al final, un resumen (promedio, peores momentos).

var tiempos: PackedFloat32Array = []
var ultimo := 0
var lbl: Label
var acum := 0.0
var cuadros := 0
var midiendo := true
var fase := "pueblo":         # main.gd la cambia a "combate"
	set(v):
		if v == "cargando mapa" and fase != v:
			cargas[0] += 1
		fase = v
var _fase_previa := "pueblo"  # la parte que se medía antes de cambiar de zona (vuelve al terminar la carga)
var cargas := [0, 0.0, 0.0]   # cambios de zona: cuántos, el cuadro más largo (ms), tiempo total (ms)
var evento := "inicio":       # lo último que pasó (lo anota main.gd), para saber qué causa cada tirón
	set(v):
		evento = v
		evento_us = Time.get_ticks_usec()
var evento_us := 0
var por_fase := {}            # fase -> [suma de ms, cuadros]
var tirones_lista: Array = [] # {ms, fase, evento, t}
var t0 := 0
var dib_fase := {}            # fase -> [suma de llamadas de dibujo, cuadros]
static var _guardado := {}    # el recorrido de prueba cruza mapas: lo medido se junta aquí

static func limpiar() -> void:
	_guardado = {}

func _exit_tree() -> void:
	if Config.recorrido:
		_guardado = {"tiempos": tiempos, "por_fase": por_fase, "tirones": tirones_lista, "dib": dib_fase, "t0": t0, "cargas": cargas, "fase": fase if fase != "cargando mapa" else _fase_previa}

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
	if Config.recorrido and not _guardado.is_empty():
		tiempos = _guardado.tiempos
		por_fase = _guardado.por_fase
		tirones_lista = _guardado.tirones
		dib_fase = _guardado.dib
		t0 = _guardado.t0
		cargas = _guardado.get("cargas", cargas)
		_fase_previa = _guardado.get("fase", "pueblo")
	if Config.recorrido:
		fase = "cargando mapa"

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
	if midiendo and fase == "cargando mapa":   # con la pantalla en negro: se anota aparte, no es un tirón al jugar
		cargas[1] = maxf(cargas[1], d)
		cargas[2] += d
	elif midiendo and d < 1000.0:
		tiempos.append(d)
		if tiempos.size() > 30:
			var pf: Array = por_fase.get(fase, [0.0, 0])
			por_fase[fase] = [pf[0] + d, pf[1] + 1]
			if d > 70.0:
				tirones_lista.append({"ms": d, "fase": fase, "evento": evento, "t": (ahora - t0) / 1e6, "tras": (ahora - evento_us) / 1000.0 - d})
	acum += d
	cuadros += 1
	var dib := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if midiendo and fase != "cargando mapa":
		var df: Array = dib_fase.get(fase, [0, 0])
		dib_fase[fase] = [df[0] + dib, df[1] + 1]
	if acum >= 500.0:
		if Config.recorrido and OS.get_environment("GRABANDO") != "":   # en el video los FPS del servidor no dicen nada
			lbl.text = "%d dibujos · %s" % [dib, fase]
		elif Config.recorrido:
			lbl.text = "%d FPS · %d dibujos · %s" % [roundi(cuadros * 1000.0 / acum), dib, fase]
		else:
			lbl.text = "%d FPS · calidad %s" % [roundi(cuadros * 1000.0 / acum), Config.calidad]
		acum = 0.0
		cuadros = 0

## el mapa nuevo ya está a la vista: se sigue midiendo la parte de antes
func fin_carga() -> void:
	if fase == "cargando mapa":
		fase = _fase_previa

## llamadas de dibujo promedio de cada parte (no depende del equipo: sirve para comparar)
func dibujos_por_parte() -> Array:
	var r := []
	for f in dib_fase:
		var dd: Array = dib_fase[f]
		r.append("%s: %d" % [f, roundi(float(dd[0]) / maxi(1, dd[1]))])
	return r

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
			if f == "cargando mapa":
				continue
			var dd: Array = dib_fase.get(f, [0, 1])
			fases.append("%s: %d FPS (%d dibujos)" % [f, roundi(1000.0 * por_fase[f][1] / por_fase[f][0]), roundi(float(dd[0]) / maxi(1, dd[1]))])
		var filas := []
		for i in range(0, fases.size(), 2):
			filas.append("   ·   ".join(fases.slice(i, i + 2)))
		v.add_child(_texto("Por parte:\n" + "\n".join(filas), 28, Color(0.8, 0.85, 0.95)))
		# dónde fueron los tirones (solo jugando: los cambios de zona van aparte, tapados)
		var donde := {}
		for x in tirones_lista:
			donde[x.fase] = donde.get(x.fase, 0) + 1
		var partes := []
		for f in donde:
			partes.append("%s %d" % [f, donde[f]])
		var txt := []
		for i in range(0, partes.size(), 5):   # de a 5 por línea, para que quepa en cualquier pantalla
			txt.append(("Tirones por parte: " if i == 0 else "") + " · ".join(partes.slice(i, i + 5)))
		var peores := tirones_lista.duplicate()
		peores.sort_custom(func(a, b): return a.ms > b.ms)
		for x in peores.slice(0, 3):
			txt.append("%.0f ms en %s (%.0f ms después de %s)" % [x.ms, x.fase, maxf(x.tras, 0.0), x.evento])
		if cargas[0] > 0:
			txt.append("Cambios de zona: %d, tapados con pantalla negra (%.1f s en promedio)" % [cargas[0], cargas[2] / 1000.0 / cargas[0]])
		if txt:
			v.add_child(_texto("\n".join(txt), 24, Color(0.7, 0.74, 0.82)))
		v.add_child(_texto("Calidad: %s" % Config.calidad, 32, Color(0.8, 0.85, 0.95)))
		var nota := "Va fluido." if r.prom >= 50 else ("Se puede jugar, con algo de tirones." if r.prom >= 28 else "Va lento en este equipo.")
		v.add_child(_texto(nota, 34, Color(0.7, 1, 0.7) if r.prom >= 50 else Color(1, 0.8, 0.5)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	var b1 := _boton("Ver de nuevo")
	if _guardado.has("tiempos") or dib_fase.size() > 2:   # recorrido de prueba: se repite desde el principio
		b1.pressed.connect(func(): Medidor.empezar_recorrido(get_tree()))
	else:
		b1.pressed.connect(func(): get_tree().reload_current_scene())
	h.add_child(b1)
	var b2 := _boton("Cambiar calidad")
	b2.pressed.connect(func(): Config.iniciado = false; get_tree().change_scene_to_file("res://escenas/inicio.tscn"))
	h.add_child(b2)
	add_child(panel)
	mouse_filter = Control.MOUSE_FILTER_STOP
	panel.reset_size()
	panel.position = (get_viewport_rect().size - panel.size) * 0.5
	var foto := OS.get_environment("FOTO_RESUMEN")   # pruebas: foto de la tabla y cierra
	if foto != "":
		await get_tree().create_timer(1.5).timeout
		get_viewport().get_texture().get_image().save_png(foto)
		get_tree().quit()

## recorrido de prueba desde cero (pantalla de inicio o «Ver de nuevo»)
static func empezar_recorrido(tree: SceneTree) -> void:
	limpiar()
	Config.recorrido = true
	Config.recorrido_paso = 0
	Partida.borrar()
	Config.continuar = false
	Config.mapa = "villa_musgo"
	Config.llegada = null
	Config.grieta = {}
	Config.modo = "jugar"
	Config.iniciado = true
	tree.change_scene_to_file("res://escenas/main.tscn")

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
