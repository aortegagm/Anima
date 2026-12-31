class_name Menu
extends Control
## Menú de pausa de la parte jugable (prueba 6): Equipo (tu ánima, nivel, PS, EXP y ataques)
## y Mochila (pociones que curan a tu ánima). Se abre con el botón «Menú» o con Esc / M.

signal cerrado

var j                              # jugar.gd
var _pest := "equipo"
var _cuerpo: Control
var _tabs := {}
var _anim_t := 0.0
var _foto: TextureRect
var _fotos: Array = []
var _aviso: Label

const OBJETOS := {
	"pocion": ["Poción", "Cura 20 PS a tu ánima.", 20],
	"superpocion": ["Superpoción", "Cura 50 PS a tu ánima.", 50],
	"esfera": ["Esfera de captura", "Para atrapar ánimas salvajes (en una próxima prueba).", 0],
}

func abrir(jugar) -> void:
	j = jugar
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fondo := ColorRect.new()
	fondo.color = Color(0.02, 0.03, 0.06, 0.72)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.11, 0.17, 0.97)
	sb.border_color = Color(1, 0.86, 0.5, 0.8)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(36)
	panel.add_theme_stylebox_override("panel", sb)
	panel.position = Vector2(260, 120)
	panel.size = Vector2(1400, 840)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 28)
	panel.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	v.add_child(h)
	for t in [["Equipo", "equipo"], ["Mochila", "mochila"], ["Constelación", "constelacion"]]:
		var b := _boton(t[0], Vector2(300, 90))
		var k: String = t[1]
		b.pressed.connect(func(): _mostrar(k))
		_tabs[k] = b
		h.add_child(b)
	var esp := Control.new()
	esp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(esp)
	var cerrar := _boton("Volver al juego", Vector2(380, 90))
	cerrar.pressed.connect(_cerrar)
	h.add_child(cerrar)
	_cuerpo = VBoxContainer.new()
	_cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_cuerpo)
	_aviso = _t("", 34, Color("#a8f080"), true)
	v.add_child(_aviso)
	_mostrar("equipo")
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)

func _process(dt: float) -> void:
	_anim_t += dt
	if _foto and not _fotos.is_empty():
		_foto.texture = _fotos[int(_anim_t * 6.0) % _fotos.size()]

func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_ESCAPE, KEY_M]:
		get_viewport().set_input_as_handled()
		_cerrar()

func _cerrar() -> void:
	set_process_input(false)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.12)
	await tw.finished
	cerrado.emit()
	queue_free()

func _mostrar(k: String) -> void:
	if k == "constelacion":
		abrir_constelacion()
		return
	_pest = k
	for t in _tabs:
		_tabs[t].modulate = Color(1, 0.9, 0.55) if t == k else Color(0.7, 0.7, 0.75)
	for c in _cuerpo.get_children():
		c.queue_free()
	_foto = null
	if k == "equipo":
		_equipo()
	else:
		_mochila()

var _sel := 0

func _equipo() -> void:
	j.guardar_lider()
	_sel = clampi(_sel, 0, j.equipo.size() - 1)
	var e: Dictionary = j.equipo[_sel]
	var info: Array = j.ANIMA[e.k]
	# fila con todo el equipo
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 14)
	_cuerpo.add_child(fila)
	for i in j.equipo.size():
		var ei: Dictionary = j.equipo[i]
		var b := _boton(("★ " if i == 0 else "") + j.ANIMA[ei.k][0], Vector2(200, 64))
		b.add_theme_font_size_override("font_size", 26)
		b.modulate = Color(1, 0.9, 0.55) if i == _sel else Color(0.75, 0.75, 0.8)
		var ii: int = i
		b.pressed.connect(func():
			_sel = ii
			_mostrar("equipo"))
		fila.add_child(b)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 48)
	_cuerpo.add_child(h)
	# dibujo animado del ánima (su animación de reposo, grande)
	var izq := VBoxContainer.new()
	izq.add_theme_constant_override("separation", 14)
	h.add_child(izq)
	var marco := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.2, 0.28)
	sb.set_corner_radius_all(16)
	marco.add_theme_stylebox_override("panel", sb)
	marco.custom_minimum_size = Vector2(360, 360)
	izq.add_child(marco)
	_foto = TextureRect.new()
	_foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_foto.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_foto.custom_minimum_size = Vector2(340, 340)
	_fotos = Arte.tira(e.k, "reposo", "frente")
	if _fotos.is_empty():
		_fotos = Arte.frames("animas", e.k, "reposo", "frente")
	marco.add_child(_foto)
	if _sel > 0:
		var pb := _boton("Poner primero", Vector2(360, 72))
		pb.add_theme_font_size_override("font_size", 28)
		pb.pressed.connect(func():
			j.poner_primero(_sel)
			_avisar("%s ahora te sigue y pelea." % info[0], Color("#a8f080"))
			_sel = 0
			_mostrar("equipo"))
		izq.add_child(pb)
	var d := VBoxContainer.new()
	d.add_theme_constant_override("separation", 12)
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(d)
	d.add_child(_t("%s   Nv. %d" % [info[0], e.nivel], 52, Color(1, 0.9, 0.6)))
	d.add_child(_tipos(info[1]))
	var mx: int = 26 + int(e.nivel) * 3
	var hp: int = mx if int(e.hp) < 0 else int(e.hp)
	d.add_child(_barra("PS", float(hp) / mx, "%d / %d" % [hp, mx], Color("#6ee06a") if hp > mx * 0.5 else (Color("#f0c040") if hp > mx * 0.2 else Color("#f05a4a"))))
	var nec: int = int(e.nivel) * 12
	d.add_child(_barra("EXP", float(e.exp) / nec, "%d / %d" % [e.exp, nec], Color("#58b8f0")))
	d.add_child(_t("Ataques", 30, Color(0.75, 0.8, 0.9)))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 12)
	d.add_child(g)
	for mk in info[2]:
		var mv: Array = j.MOV[mk]
		var c := PanelContainer.new()
		var s2 := StyleBoxFlat.new()
		s2.bg_color = Color(j.TIPO_COL[mv[1]]).darkened(0.45)
		s2.border_color = Color(j.TIPO_COL[mv[1]])
		s2.set_border_width_all(3)
		s2.set_corner_radius_all(12)
		s2.set_content_margin_all(12)
		c.add_theme_stylebox_override("panel", s2)
		c.custom_minimum_size = Vector2(400, 0)
		var cv := VBoxContainer.new()
		c.add_child(cv)
		cv.add_child(_t(mv[0], 30, Color.WHITE, false))
		var pot: String = ("Potencia %d" % mv[2]) if mv[2] > 0 else "Apoyo"
		cv.add_child(_t("%s · %s · recarga %.1f s" % [_nombre_tipo(mv[1]), pot, mv[3]], 22, Color(0.85, 0.88, 0.95), false))
		g.add_child(c)

func _mochila() -> void:
	var lst := VBoxContainer.new()
	lst.add_theme_constant_override("separation", 18)
	_cuerpo.add_child(lst)
	for k in OBJETOS:
		var o: Array = OBJETOS[k]
		var n: int = j.mochila.get(k, 0)
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 30)
		lst.add_child(fila)
		var tx := VBoxContainer.new()
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(tx)
		tx.add_child(_t("%s   ×%d" % [o[0], n], 40, Color(1, 0.92, 0.7) if n > 0 else Color(0.55, 0.55, 0.6), false))
		tx.add_child(_t(o[1], 24, Color(0.75, 0.8, 0.9), false))
		if o[2] > 0:
			var b := _boton("Usar", Vector2(220, 84))
			b.disabled = n <= 0
			var kk: String = k
			b.pressed.connect(func(): _usar(kk))
			fila.add_child(b)
	lst.add_child(_t("Las pociones curan a tu ánima fuera del combate. El pozo de la plaza la cura entera.", 24, Color(0.6, 0.65, 0.75), false))

var _const: Constelacion = null

func abrir_constelacion() -> void:
	j.guardar_lider()
	_const = Constelacion.new()
	get_parent().add_child(_const)
	_const.abrir(j)
	visible = false
	await _const.cerrado
	_const = null
	visible = true
	_mostrar(_pest)

func _usar(k: String) -> void:
	var mx: int = 26 + j.nivel_yo * 3
	var hp: int = mx if j._hp_yo < 0 else j._hp_yo
	if hp >= mx:
		_avisar("%s ya tiene los PS llenos." % j.ANIMA[j.inicial][0], Color("#ffe0a0"))
		return
	j.mochila[k] -= 1
	hp = mini(mx, hp + int(OBJETOS[k][2]))
	j._hp_yo = -1 if hp >= mx else hp
	j.m.sfx("aparece", -6.0)
	_avisar("¡%s recupera PS! (%d / %d)" % [j.ANIMA[j.inicial][0], hp, mx], Color("#a8f080"))
	_mostrar("mochila")

func _avisar(txt: String, col: Color) -> void:
	_aviso.text = txt
	_aviso.add_theme_color_override("font_color", col)
	_aviso.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(_aviso, "modulate:a", 0.0, 0.5)

# ---------------------------------------------------------------- piezas
func _boton(s: String, sz: Vector2) -> Button:
	var b := Medidor._boton(s)
	b.custom_minimum_size = sz
	return b

func _t(s: String, size: int, col: Color, centro := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if centro:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _nombre_tipo(t: String) -> String:
	return {"normal": "Normal", "fuego": "Fuego", "agua": "Agua", "planta": "Planta", "electrico": "Eléctrico",
		"roca": "Roca", "viento": "Viento", "bicho": "Bicho", "sombra": "Sombra", "mente": "Mente"}.get(t, t)

func _tipos(ts: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	for t in ts:
		var c := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(j.TIPO_COL[t])
		sb.set_corner_radius_all(10)
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		c.add_theme_stylebox_override("panel", sb)
		c.add_child(_t(_nombre_tipo(t), 28, Color.WHITE))
		h.add_child(c)
	return h

func _barra(nombre: String, f: float, txt: String, col: Color) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	var l := _t(nombre, 30, Color(0.8, 0.85, 0.95))
	l.custom_minimum_size = Vector2(90, 0)
	h.add_child(l)
	var fondo := ColorRect.new()
	fondo.color = Color(0.05, 0.06, 0.1)
	fondo.custom_minimum_size = Vector2(520, 30)
	h.add_child(fondo)
	var barra := ColorRect.new()
	barra.color = col
	barra.size = Vector2(520 * clampf(f, 0.0, 1.0), 30)
	fondo.add_child(barra)
	h.add_child(_t(txt, 28, Color.WHITE))
	return h
