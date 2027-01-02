class_name Main
extends Node2D
## Prueba de Ánima en Godot: Villa Musgo y un combate, contados como una escena guionada
## para grabarla en video (Godot «Movie Maker»). Personajes y ánimas: dibujos de PixelLab (las poses
## que faltaban, hechas en Blender desde esos dibujos); pueblo: Blender; ataques: efectos 3D con partículas y luz (efectos3d.gd).

const T := Vector2(32, 20)

var world: Node2D
var ysort: Node2D
var fx: Fx
var post: ColorRect
var post_mat: ShaderMaterial
var ui: UI
var cam: Node2D
var mundo: Mundo3D
var fx3: Efectos3D
var medidor: Medidor
var cam_off := Vector2.ZERO
var cam_target := Vector2.ZERO
var cam_follow: Node2D = null
var cam_speed := 3.0
var shake := 0.0
var arena: Node2D
var arena_on := 0.0
var arena_c := Vector2(14.5, 10.8)
var L: Dictionary
var A := {}           # actores por nombre
var music: AudioStreamPlayer
var musicas := {}         # nombre -> su propio AudioStreamPlayer (pueblo, combate, victoria)
var sfx_por_nombre := {}   # nombre -> su propio AudioStreamPlayer
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	if OS.get_environment("RECORRIDO") != "" and not Config.recorrido_env:   # recorrido de prueba desde la consola
		Config.recorrido_env = true
		Config.recorrido = true
		Config.recorrido_paso = 0
		Medidor.limpiar()
		Partida.borrar()
	if Config.es_web() and not Config.iniciado:   # pruebas en el navegador: ?mapa=ruta1 entra directo a ese mapa
		var q := str(JavaScriptBridge.eval("location.search", true))
		var rm := RegEx.create_from_string("[?&]mapa=([a-z0-9_]+)").search(q)
		if rm:
			Config.mapa = rm.get_string(1)
			Config.modo = "jugar"
			Config.iniciado = true
	if Config.es_web() and not Config.iniciado:   # en el navegador: primero la pantalla de inicio
		get_tree().change_scene_to_file.call_deferred("res://escenas/inicio.tscn")
		return
	print("main: armando escena")
	rng.seed = 7
	Engine.time_scale = VEL
	var jugando := Config.modo == "jugar" or OS.get_environment("SALTAR") == "jugar"
	if OS.get_environment("MAPA") != "" and not Config.iniciado:
		Config.mapa = OS.get_environment("MAPA")
	if OS.get_environment("CONTINUAR") != "" and not Config.iniciado and Partida.existe():   # pruebas: seguir la partida guardada
		Config.continuar = true
		Config.mapa = Partida.cargar().get("mapa", "villa_musgo")
		Config.iniciado = true
	if jugando and Config.mapa == "dng" and Config.grieta.is_empty():   # partida guardada dentro: vuelves a la entrada
		Config.mapa = "villa_musgo"
	if jugando and Config.mapa == "dng":   # Grieta Ánima: el mapa se genera al azar (grieta.gd)
		L = Config.grieta.L
	elif jugando:   # los mapas del juego completo (datos/mapas, sacados del juego en JavaScript)
		Config.mapa = Config.MAPA_VIEJO.get(Config.mapa, Config.mapa)
		if not FileAccess.file_exists("res://datos/mapas/%s.json" % Config.mapa):
			Config.mapa = "villa_musgo"
		L = Arte.json("res://datos/mapas/%s.json" % Config.mapa)
	else:
		L = Arte.json("res://datos/villa.json")
	var meta: Dictionary = Arte.json("res://arte/props.json")
	# el pueblo en 3D real; lo 2D (efectos, círculo del combate, textos) se dibuja encima, alineado
	mundo = Mundo3D.new()
	add_child(mundo)
	if L.get("grieta", false):
		mundo._tex[L.suelo] = Grieta.suelo(L)
	mundo.build(L, meta)
	fx3 = Efectos3D.new()
	fx3.mundo = mundo
	fx3.main = self
	mundo.add_child(fx3)
	world = Node2D.new()
	add_child(world)
	arena = Node2D.new()
	arena.z_index = -5
	arena.draw.connect(_draw_arena)
	world.add_child(arena)
	ysort = Node2D.new()
	ysort.y_sort_enabled = true
	world.add_child(ysort)
	if not (L.get("interior", false) or L.get("cueva", false) or L.get("cerrado", false) or L.get("grieta", false)):
		var amb := Ambiente.new()   # mariposas: solo al aire libre
		amb.size = Vector2(L.w, L.h) * T
		world.add_child(amb)
	fx = Fx.new()
	world.add_child(fx)
	var luz := Luces.new()
	luz.size = Vector2(L.w, L.h) * T
	world.add_child(luz)
	cam = Node2D.new()   # punto que mira la cámara 3D (en píxeles del plano 2D)
	world.add_child(cam)
	# filtro de pantalla tipo HD-2D (sobre el mundo, debajo de la interfaz)
	var post_layer := CanvasLayer.new()
	post_layer.layer = 1
	add_child(post_layer)
	post = ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)   # toda la pantalla, aunque sea más ancha que 16:9
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new()
	post_mat = pm
	pm.shader = load("res://shaders/hd2d.gdshader")
	post.material = pm
	if L.get("interior", false) or L.get("cueva", false) or L.get("cerrado", false):   # bajo techo no entran rayos de sol
		pm.set_shader_parameter("rays", 0.0)
	if L.get("cueva", false):
		pm.set_shader_parameter("fog_col", Vector3(0.05, 0.04, 0.07))
	post_layer.add_child(post)
	var layer := CanvasLayer.new()
	layer.layer = 2
	layer.scale = Vector2(4, 4)
	add_child(layer)
	ui = UI.new()
	layer.add_child(ui)
	if jugando:
		ui.fade_a = 1.0   # el mapa nuevo se arma tapado (jugar.gd lo destapa cuando ya está listo)
	ui.blip.connect(func(): sfx("blip", -14.0))
	Config.aplicar(get_viewport(), mundo.sol, pm)
	if Config.es_web() or Config.recorrido or OS.get_environment("MEDIR") != "" or OS.get_environment("PERFIL") != "" or OS.get_environment("DIBUJOS") != "":
		var ml := CanvasLayer.new()
		ml.layer = 10
		add_child(ml)
		medidor = Medidor.new()
		ml.add_child(medidor)
	_cast()
	# Un reproductor fijo por sonido, que suena una vez en silencio al cargar. Antes había 8 reproductores
	# compartidos y se les cambiaba el sonido: en el navegador, cada cambio vuelve a preparar el audio y
	# eso daba un tirón cada vez que sonaba un efecto largo (chorro, aparece).
	for f in DirAccess.get_files_at("res://sonido"):
		var nombre := f.trim_suffix(".import").trim_suffix(".wav")
		var path := "res://sonido/%s.wav" % nombre
		if nombre in sfx_por_nombre or nombre in musicas or not ResourceLoader.exists(path):
			continue
		var p := AudioStreamPlayer.new()
		p.stream = _wav(path)
		if nombre in ["pueblo", "combate", "victoria"]:
			var w: AudioStreamWAV = p.stream
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_end = int(w.get_length() * w.mix_rate)
			p.volume_db = -80.0
			add_child(p)
			p.play()
			musicas[nombre] = p
			continue
		p.max_polyphony = 4
		p.volume_db = -80.0
		add_child(p)
		p.play()
		sfx_por_nombre[nombre] = p
	await get_tree().create_timer(0.3).timeout
	for n in sfx_por_nombre:
		sfx_por_nombre[n].stop()
	for n in musicas:
		musicas[n].stop()
	print("main: lista (%d sonidos)" % sfx_por_nombre.size())
	director()

func _prop(k: String, p: Vector2, meta: Dictionary) -> void:
	var s := Sprite2D.new()
	s.texture = Arte.tex("res://arte/props/%s.png" % k)
	s.centered = false
	var an: Array = meta[k].anchor
	s.offset = -Vector2(an[0], an[1])
	s.position = (p * T).round()
	ysort.add_child(s)

func actor(name: String, folder: String, key: String, p: Vector2, v := "frente") -> Actor:
	var a := Actor.new().setup(folder, key)
	a.at(p)
	a.view = v
	ysort.add_child(a)
	mundo.add_actor(a)
	A[name] = a
	return a

func _cast() -> void:
	if Config.modo == "jugar" or OS.get_environment("SALTAR") == "jugar":   # la gente de cada mapa sale de sus datos
		actor("player", "gente", "player", Vector2(24.5, 20.15), "frente")
		for g in L.get("gente", []):
			if g.has("criatura"):   # legendarios y alfas colosales: se ven como el ánima
				var cr = g.criatura
				var an := actor(g.id, "animas", String(cr[0] if cr is Array else cr), Vector2(g.x, g.y), g.vista)
				if g.id == "dng_boss":
					an.px_scale *= 1.35
					an.aura = Color(1.0, 0.12, 0.25, 0.8)
				else:
					an.px_scale *= 1.25
			else:
				actor(g.id, "gente", g.look, Vector2(g.x, g.y), g.vista)
		return
	actor("player", "gente", "player", Vector2(24.5, 20.15), "frente")
	actor("abuela", "gente", "abuela", Vector2(9.5, 15.9), "frente")
	actor("nino", "gente", "nino", Vector2(11.5, 8.7), "lado")
	actor("chica", "gente", "chica", Vector2(23.0, 14.5), "izq")
	actor("tomas", "gente", "tomas", Vector2(18.6, 10.6), "izq")

# ---------------------------------------------------------------- sonido
func sfx(name: String, db := -6.0) -> void:
	if medidor:
		medidor.evento = "sonido «%s»" % name
	var path := "res://sonido/%s.wav" % name
	if not ResourceLoader.exists(path):
		return
	var p: AudioStreamPlayer = sfx_por_nombre.get(name)
	if p:
		p.volume_db = db
		p.play()

var _wavs := {}
func _wav(path: String) -> AudioStream:
	if not _wavs.has(path):
		_wavs[path] = load(path)
	return _wavs[path]

func play_music(name: String) -> void:
	var path := "res://sonido/%s.wav" % name
	if not ResourceLoader.exists(path):
		return
	# cada pista tiene su propio reproductor, preparado al cargar (cambiar la pista de un reproductor
	# daba un tirón en el navegador: el último que quedaba, al empezar la música de victoria)
	if music and music.playing:
		music.stop()
	music = musicas.get(name)
	if music:
		music.volume_db = -9.0
		music.play()

# ---------------------------------------------------------------- cámara
var quitados := {}      # casillas cuyo obstáculo ya se quitó (Cortar, Romper): jugar.gd las marca
var _obst: Array = []   # para CHOQUES=1: rectángulos sólidos (x0, z0, x1, z1) en casillas
var _choques := {}
func _armar_obst() -> void:
	if _obst.is_empty():
		for d in L.deco:
			if d.get("solid", false) and not (d.has("tile") and quitados.has("%d,%d" % [d.tile[0], d.tile[1]])):
				_obst.append([d.k, d.x - 0.3, d.y - 0.25, d.x + 0.3, d.y + 0.25])
		for b in L.buildings:
			_obst.append([b.sprite, b.x, b.y, b.x + b.w, b.y + b.h])
			if b.sprite == "gimnasio":
				var dx: float = b.x + b.w / 2.0
				var z1: float = b.y + b.h
				for cx in [dx - 1.95, dx - 0.95, dx + 0.95, dx + 1.95]:
					_obst.append(["columna", cx - 0.25, z1 + 0.85, cx + 0.25, z1 + 1.35])
				for bx in [dx - 2.95, dx + 2.95]:
					_obst.append(["arbusto", bx - 0.35, z1 + 1.1, bx + 0.35, z1 + 1.5])

func _revisar_choques() -> void:
	_armar_obst()
	for k in A:
		var a: Actor = A[k]
		if a.faded or not a.visible:
			continue
		var p := a.position / T
		for o in _obst:
			if p.x > o[1] and p.x < o[3] and p.y > o[2] and p.y < o[4]:
				var key := "%s en %s (%.1f, %.1f)" % [k, o[0], o[1], o[2]]
				if not _choques.has(key):
					_choques[key] = true
					print("CHOQUE t=%.1f %s pos=(%.2f, %.2f)" % [Time.get_ticks_msec() / 1000.0, key, p.x, p.y])

static var _foto_n := 0
var _foto_t := 0.0
var _foto_cada := float(OS.get_environment("FOTO_CADA")) if OS.get_environment("FOTO_CADA") != "" else 0.0
func _process(dt: float) -> void:
	if _foto_cada > 0.0:   # FOTO_CADA=2 FOTOS=carpeta: una foto cada 2 s (para revisar sin grabar video)
		_foto_t += dt
		if _foto_t >= _foto_cada:
			_foto_t = 0.0
			_foto_n += 1
			get_viewport().get_texture().get_image().save_png("%s/f%03d.png" % [OS.get_environment("FOTOS"), _foto_n])
	if OS.get_environment("CHOQUES") != "":
		_revisar_choques()
	if cam_fight and ign and bur:
		# la arena (rectangular) se ve entera: la cámara queda en su centro y solo se inclina un poco
		# hacia donde están las ánimas
		var medio := (ign.position + bur.position) * 0.5
		cam_target = arena_c * T + (medio - arena_c * T) * 0.15 + Vector2(0, -14)
		# los botones de ataque ocupan la franja derecha de la pantalla: la arena se corre a la
		# izquierda para que nunca quede una ánima tapada, y en pantallas más angostas (16:9) la
		# cámara se aleja lo justo para que la arena entera quepa en lo libre
		var vp := get_viewport().get_visible_rect().size
		var libre := vp.x - 640.0 * vp.y / 1080.0
		var esc := minf(3.48 * vp.y / 1080.0, libre / 470.0)   # px de pantalla por px del mapa
		mundo.dist = move_toward(mundo.dist, 21.0 * 3.48 * vp.y / 1080.0 / esc, dt * 6.0)
		var borde := vp.x * 0.5 + (Jugar.RX + 12.0) * esc   # borde derecho de la arena en pantalla
		_lente_meta = maxf(0.0, borde - (libre - 24.0))
	else:
		_lente_meta = 0.0
	if not (cam_fight and ign and bur) and cam_follow:
		cam_target = cam_follow.position + Vector2(0, -16)
	cam.position = cam.position.lerp(cam_target, 1.0 - exp(-cam_speed * dt))
	if shake > 0.0:
		shake = max(0.0, shake - dt * 18.0)
		cam_off = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake
	else:
		cam_off = Vector2.ZERO
	mundo.aim(cam.position, cam_off)
	_lente(dt)
	world.transform = mundo.overlay(Vector3(arena_c.x, mundo.alt(arena_c.x, arena_c.y), arena_c.y) if cam_fight else Vector3.INF)
	# ver a través de casas y árboles que tapan a tu personaje (shaders/ver_jug.gdshaderinc)
	var pj: Actor = A.get("player") if A.has("player") else null
	if pj and is_instance_valid(pj) and pj.visible:
		var p3: Vector3 = mundo.to3(pj.position, 18.0)
		RenderingServer.global_shader_parameter_set("jug_ver", Vector4(p3.x, p3.y, p3.z, 1.0))
	else:
		RenderingServer.global_shader_parameter_set("jug_ver", Vector4(0, 0, 0, 0))
	var antes := arena_on
	arena_on = move_toward(arena_on, 1.0 if arena_visible else 0.0, dt * 2.0)
	arena.queue_redraw()
	if arena_on != antes or (arena_on > 0.0 and Engine.get_process_frames() % 30 == 0):
		# lo que tapa la arena se desvanece (shaders sprite3d y sprite3d_lote); hacia el sur se
		# agranda porque lo alto de adelante tapa a las ánimas del borde de abajo
		var rx := Jugar.RX / T.x + 0.6
		var ry := Jugar.RY / T.y
		RenderingServer.global_shader_parameter_set("arena_zona", Vector4(arena_c.x - rx, arena_c.y - ry - 0.6, arena_c.x + rx, arena_c.y + ry + 2.6))
		RenderingServer.global_shader_parameter_set("arena_fade", ease(arena_on, 0.6))

var arena_visible := false

## En combate la imagen se corre a la izquierda con un desplazamiento de lente (proyección
## «frustum» con offset): la arena queda libre de los botones sin girar la perspectiva, así el
## rectángulo se sigue viendo derecho
var _lente_meta := 0.0
var _lente_px := 0.0
func _lente(dt: float) -> void:
	_lente_px = move_toward(_lente_px, _lente_meta, dt * 900.0)
	var c3 := mundo.cam3
	if c3 == null:
		return
	if _lente_px < 0.5:
		if c3.projection != Camera3D.PROJECTION_PERSPECTIVE:
			c3.projection = Camera3D.PROJECTION_PERSPECTIVE
		return
	var alto := 2.0 * c3.near * tan(deg_to_rad(c3.fov) * 0.5)
	c3.projection = Camera3D.PROJECTION_FRUSTUM
	c3.size = alto
	c3.frustum_offset = Vector2(_lente_px / get_viewport().get_visible_rect().size.y * alto, 0.0)

func _draw_arena() -> void:
	if arena_on <= 0.0:
		return
	# arena rectangular: fondo apenas oscurecido, borde doble con esquinas marcadas, línea central y
	# puntos que recorren el borde (el mismo borde que limita a las ánimas, jugar.gd). Cada punto se
	# proyecta con la cámara 3D de verdad (_pa), así el rectángulo calza con el suelo aunque la
	# cámara no mire justo al centro de la arena
	var c := (arena_c * T).round()
	var k := ease(arena_on, 0.5)
	var hx := Jugar.RX * k
	var hy := Jugar.RY * k
	var al := arena_on
	var esq := [c + Vector2(-hx, -hy), c + Vector2(hx, -hy), c + Vector2(hx, hy), c + Vector2(-hx, hy)]
	var q4 := PackedVector2Array()
	for p in esq:
		q4.append(_pa(p))
	arena.draw_colored_polygon(q4, Color(0.05, 0.08, 0.12, 0.16 * al))
	_linea_a(esq, Color(1, 0.96, 0.78, 0.55 * al), 1.0)
	var esq2 := [c + Vector2(-hx + 4, -hy + 4), c + Vector2(hx - 4, -hy + 4), c + Vector2(hx - 4, hy - 4), c + Vector2(-hx + 4, hy - 4)]
	_linea_a(esq2, Color(1, 1, 1, 0.16 * al), 1.0)
	# esquinas: escuadras más gruesas
	var e := 14.0
	var col := Color(1, 0.9, 0.55, 0.95 * al)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var q := c + Vector2(hx * sx, hy * sy)
			arena.draw_line(_pa(q), _pa(q - Vector2(e * sx, 0)), col, 2.0)
			arena.draw_line(_pa(q), _pa(q - Vector2(0, e * 0.6 * sy)), col, 2.0)
	# línea central y círculo chico al medio
	arena.draw_line(_pa(c + Vector2(0, -hy + 3)), _pa(c + Vector2(0, hy - 3)), Color(1, 1, 1, 0.22 * al), 1.0)
	var pts := PackedVector2Array()
	for i in 25:
		var a := TAU * i / 24.0
		pts.append(_pa(c + Vector2(cos(a) * 16.0, sin(a) * 7.0) * k))
	arena.draw_polyline(pts, Color(1, 1, 1, 0.22 * al), 1.0)
	# puntos que recorren el perímetro
	var per := 4.0 * (hx + hy)
	var t := fmod(Time.get_ticks_msec() / 1000.0 * 24.0, 24.0)
	var d := t
	while d < per:
		arena.draw_rect(Rect2(_pa(_borde_rect(c, hx, hy, d)).round() - Vector2(1, 1), Vector2(2, 2)), Color(1, 1, 1, 0.5 * al))
		d += 24.0

## punto del suelo (px del mapa) -> coordenadas locales de la capa 2D, con la perspectiva exacta
func _pa(p: Vector2) -> Vector2:
	if mundo == null or mundo.cam3 == null:
		return p
	return world.transform.affine_inverse() * mundo.cam3.unproject_position(mundo.to3(p))

## borde cerrado, partido en tramos cortos (la perspectiva curva un poco las rectas largas)
func _linea_a(esq: Array, col: Color, w: float) -> void:
	var pl := PackedVector2Array()
	for i in 4:
		var a: Vector2 = esq[i]
		var b: Vector2 = esq[(i + 1) % 4]
		for j in 8:
			pl.append(_pa(a.lerp(b, j / 8.0)))
	pl.append(_pa(esq[0]))
	arena.draw_polyline(pl, col, w)

## punto del borde del rectángulo a la distancia d (recorrido en el sentido del reloj desde arriba a la izquierda)
func _borde_rect(c: Vector2, hx: float, hy: float, d: float) -> Vector2:
	var w := hx * 2.0
	var h := hy * 2.0
	var o := c - Vector2(hx, hy)
	if d < w:
		return o + Vector2(d, 0)
	d -= w
	if d < h:
		return o + Vector2(w, d)
	d -= h
	if d < w:
		return o + Vector2(w - d, h)
	d -= w
	return o + Vector2(0, h - d)

func wait(s: float) -> void:
	if not is_inside_tree():   # la escena ya se cambió (otro mapa): no hay a quién esperar
		await Engine.get_main_loop().process_frame
		return
	await get_tree().create_timer(s).timeout

func cam_to(p: Vector2, spd := 3.0) -> void:
	cam_follow = null
	cam_target = p * T
	cam_speed = spd

# ---------------------------------------------------------------- guion
func director() -> void:
	var P: Actor = A.player
	var abu: Actor = A.get("abuela")
	var nin: Actor = A.get("nino")
	var chi: Actor = A.get("chica")
	var tom: Actor = A.get("tomas")
	play_music("pueblo")
	if Config.laboratorio or OS.get_environment("SALTAR") == "laboratorio":
		await laboratorio()
		return
	if Config.modo == "jugar" or OS.get_environment("SALTAR") == "jugar":
		jugar = Jugar.new()
		add_child(jugar)
		await jugar.empezar(self, OS.get_environment("INICIAL") if OS.get_environment("INICIAL") != "" else Config.inicial)
		return
	if Config.modo == "galeria" or OS.get_environment("SALTAR") == "galeria":
		await galeria()
		return
	if Config.modo == "desfile" or OS.get_environment("SALTAR") == "desfile":
		await desfile()
		return
	if OS.get_environment("SALTAR") == "combate":   # atajo para revisar: directo al combate
		P.at(Vector2(14.5, 9.2)); tom.at(Vector2(16.0, 9.3)); nin.at(Vector2(13.1, 9.0))
		cam.position = (arena_c + Vector2(0, -0.6)) * T
		cam_to(arena_c + Vector2(0, -0.6))
		await battle()
		return
	# Apertura: vista del gimnasio y paneo hacia el pueblo
	cam.position = Vector2(14.5, 5.0) * T
	cam_to(Vector2(14.5, 5.0))
	# la cámara parte mirando más de frente (se ven las montañas) y baja hasta su ángulo de juego
	mundo.pitch = 5.0
	mundo.lift = 5.5
	mundo.dist = 26.0
	var tp := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tp.tween_interval(1.6)
	tp.tween_property(mundo, "pitch", Mundo3D.PITCH_JUEGO, 5.0)
	tp.parallel().tween_property(mundo, "lift", 0.0, 5.0)
	tp.parallel().tween_property(mundo, "dist", 22.5, 5.0)
	ui.fade_a = 1.0
	var tw := create_tween()
	tw.tween_property(ui, "fade_a", 0.0, 1.2)
	fx3.precalentar()   # prepara cada efecto una vez (casi invisible) para que no den tirones la primera vez
	ui.title = {"t": 0.0, "dur": 4.2, "lines": ["VILLA MUSGO", "Prueba de estilo 5 · Godot 4 + Blender", "Ataques nuevos en 3D · más ritmo"]}
	# los vecinos se mueven mientras tanto
	_wander(nin, [Vector2(11.5, 8.8), Vector2(9.6, 8.8), Vector2(9.6, 8.3), Vector2(10.9, 8.3), Vector2(10.9, 8.8)], 40.0)   # por delante del farol y de las columnas
	_wander(chi, [Vector2(23.0, 14.5), Vector2(26.0, 14.5), Vector2(26.0, 13.6), Vector2(22.0, 13.6)], 34.0)
	await wait(2.4)
	cam_to(Vector2(14.5, 11.5), 0.9)
	await wait(2.6)
	cam_to(Vector2(22.5, 17.0), 1.0)
	await wait(2.0)
	# El protagonista sale de su casa
	sfx("puerta", -8.0)
	P.view = "frente"
	cam_follow = P
	cam_speed = 2.2
	await P.walk([Vector2(24.5, 20.7), Vector2(18.4, 20.7), Vector2(18.0, 20.15), Vector2(14.6, 20.15), Vector2(14.6, 15.9)])   # rodea el letrero
	await P.walk([Vector2(10.9, 15.9)])
	P.face("izq")
	abu.face("lado")
	await wait(0.4)
	abu.play("hablar", false, 5.0)
	await ui.say("Abuela Rosa", "Las ánimas de tipo Fuego derriten a las de Planta.")
	await ui.say("Abuela Rosa", "Hiedra, la líder del gimnasio, usa ánimas de Planta. ¡Ve preparado!")
	abu.play("reposo")
	await ui.close_dialog()
	await wait(0.3)
	abu.face("frente")
	# hacia la plaza, donde juega el niño
	await P.walk([Vector2(14.5, 15.9), Vector2(14.5, 9.2)])
	_stop_wander(nin)
	await wait(0.1)
	await nin.walk([Vector2(13.1, 9.0)], 60.0, "caminar")
	nin.face("lado")
	P.face("izq")
	await wait(0.2)
	nin.face("frente")
	nin.play("animar", false, 4.0)
	await ui.say("Leo", "¡Cuando sea mayor quiero ser líder de gimnasio!")
	nin.play("reposo")
	nin.face("lado")
	await ui.close_dialog()
	_wander(nin, [Vector2(13.1, 9.0), Vector2(10.0, 9.0), Vector2(10.0, 8.3), Vector2(10.9, 8.3), Vector2(10.9, 9.0)], 40.0)
	# Tomás lo ve y lo reta
	P.face("lado")
	await wait(0.3)
	tom.face("izq")
	tom.show_emote("!", 1.3)
	sfx("alerta", -6.0)
	await wait(0.9)
	await tom.walk([Vector2(16.4, 10.6), Vector2(16.4, 9.3), Vector2(16.0, 9.3)], 70.0)
	tom.face("izq")
	await ui.say("Tomás", "¡Eh, tú! Tienes cara de entrenador.")
	tom.play("hablar", false, 6.0)
	await ui.say("Tomás", "¡Mi Burbujo y yo te retamos a un combate!")
	tom.play("reposo")
	await ui.close_dialog()
	await battle()

var zona_combate := Rect2()   # en casillas; mientras hay un combate en el mapa, nadie entra

func _wander(a: Actor, pts: Array, spd: float) -> void:
	a.set_meta("wander", true)
	var i := 0
	while a.get_meta("wander", false):
		var q: Vector2 = pts[i % pts.size()]
		# su paseo no cruza el campo de combate: espera a que termine
		while zona_combate.has_area() and (zona_combate.has_point(q / T) or zona_combate.has_point((a.position + q) / 2.0 / T)) and a.get_meta("wander", false):
			if a.path.is_empty():
				a.action = "reposo"
			await wait(0.5)
		await a.walk([q], spd)
		if not a.get_meta("wander", false):
			break
		await wait(rng.randf_range(0.4, 1.6))
		i += 1

func _stop_wander(a: Actor) -> void:
	a.set_meta("wander", false)
	a.path = []
	a.action = "reposo"

# ---------------------------------------------------------------- combate
var ign: Actor
var bur: Actor

func mouth(a: Actor) -> Vector2:
	var right := a.view == "lado"
	return a.position + Vector2(17 if right else -17, -23) * a.tam + a.slide + a.empuje

func body(a: Actor) -> Vector2:
	return a.position + Vector2(0, -20) + a.slide

func hit_actor(a: Actor, dmg: int, side: String, kind := "") -> void:
	a.flash = 1.0
	a.play("golpe", true, 6.0)
	var dir := 1.0 if a.view == "izq" else -1.0
	var tw := create_tween()
	tw.tween_property(a, "slide", Vector2(10 * dir, 0), 0.07)
	tw.tween_property(a, "slide", Vector2.ZERO, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ui.damage(side, dmg)
	shake = 5.0 if dmg < 14 else 9.0
	fx.pop_text(body(a) + Vector2(0, -22), str(dmg), Color("#fff4f0") if dmg < 14 else Color("#ffd040"))
	sfx("golpe", -4.0)

var cb: Combate
const VEL := 1.2            # ritmo general de la escena (prueba 5: un poco más rápido)

## golpe seco: se congela un instante (en tiempo real) y sigue
func hitstop(d: float) -> void:
	Engine.time_scale = 0.03
	await get_tree().create_timer(d, true, false, true).timeout
	Engine.time_scale = VEL

## la cámara se acerca de golpe y vuelve
func kick(f := 1.0) -> void:
	var base := mundo.dist
	var tw := create_tween()
	tw.tween_property(mundo, "dist", base - f, 0.06)
	tw.tween_property(mundo, "dist", base, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
var cam_fight := false

func _hit_later(a: Actor, f: Dictionary, by: Dictionary, dmg: int, side: String, d: float) -> void:
	await wait(d)
	hit_actor(a, dmg, side)
	cb.knock(f, by, 90.0, 0.2)

func battle() -> void:
	if medidor:
		medidor.fase = "combate"
	var P: Actor = A.player
	var tom: Actor = A.tomas
	# los vecinos se acercan a mirar
	_stop_wander(A.nino)
	_stop_wander(A.chica)
	_spectate(A.nino, [Vector2(13.0, 8.6), Vector2(12.6, 8.4)])
	_spectate(A.chica, [Vector2(22.0, 13.6), Vector2(19.9, 13.6)], "izq")
	# entrada: franjas de cine, destello y letrero grande
	sfx("reto", -5.0)
	ui.bars_target = 1.0
	await wait(0.3)
	ui.flash(Color.WHITE, 0.9)
	ui.show_big("¡COMBATE!", Color("#ffd860"), 1.6, "Entrenador Tomás quiere luchar")
	play_music("combate")
	cam_to(arena_c + Vector2(0, -0.6), 2.5)
	await wait(0.6)
	# se ubican a los lados de la arena
	P.walk([Vector2(14.0, 10.8), Vector2(9.3, 10.8)], 80.0)
	await tom.walk([Vector2(15.4, 10.8), Vector2(19.7, 10.8)], 80.0)
	await wait(0.4)
	P.face("lado")
	tom.face("izq")
	arena_visible = true
	await wait(0.7)
	# lanzan sus esferas
	ign = actor("ignito", "animas", "ignito", Vector2(12.4, 11.0), "lado")
	ign.appear = 0.0
	ign.faded = true
	fx3.cola(ign)
	bur = actor("burbujo", "animas", "burbujo", Vector2(16.6, 11.0), "izq")
	bur.appear = 0.0
	bur.faded = true
	P.play("lanzar", true, 9.0)
	await wait(0.25)
	sfx("lanzar", -6.0)
	await fx.shoot("esfera", P.position + Vector2(8, -36), ign.position + Vector2(0, -6), 0.5, 22.0)
	await _release(ign)
	ui.banner("¡Adelante, Ignito!", "izq", Color("#3a7a4a"))
	tom.play("lanzar", true, 9.0)
	await wait(0.25)
	sfx("lanzar", -6.0)
	await fx.shoot("esfera", tom.position + Vector2(-8, -36), bur.position + Vector2(0, -6), 0.5, 22.0)
	await _release(bur)
	ui.set_hp("izq", "IGNITO", 7, 26, 26, Color("#f08a2c"))
	ui.set_hp("der", "BURBUJO", 6, 25, 25, Color("#5a9ee0"))
	ui.moves = [
		{"name": "Zarpazo", "key": "1", "col": Color("#a8865a"), "cd": 0.0, "max": 1.2, "fl": 0.0},
		{"name": "Ascua", "key": "2", "col": Color("#e8501e"), "cd": 0.0, "max": 1.6, "fl": 0.0},
		{"name": "Colmillo ígneo", "key": "3", "col": Color("#c8402a"), "cd": 0.0, "max": 4.0, "fl": 0.0},
		{"name": "Aura ígnea", "key": "4", "col": Color("#f08a2c"), "cd": 0.0, "max": 6.0, "fl": 0.0}]
	ui.bars_target = 0.0
	var tw := create_tween()
	tw.tween_property(ui, "hp_on", 1.0, 0.35)
	tw.parallel().tween_property(ui, "moves_on", 1.0, 0.35)
	# ---- combate en tiempo real: las dos ánimas se mueven libres por el anillo
	cb = Combate.new()
	cb.m = self
	cb.c = arena_c * T
	add_child(cb)
	var fI: Dictionary = cb.add("ignito", ign, "burbujo", 74.0, 95.0)    # Ignito busca el cuerpo a cuerpo
	var fB: Dictionary = cb.add("burbujo", bur, "ignito", 125.0, 82.0)  # Burbujo prefiere distancia
	cb.on = true
	cam_fight = true
	await wait(1.8)
	# 1. Ignito lanza Ascua; Burbujo se aparta a tiempo y la bola revienta en el suelo
	ui.use(1)
	ui.banner("Ascua", "izq", Color("#e8501e"))
	fI.busy = 0.7
	cb.face(fI)
	ign.play("disparar", true, 12.0)
	await wait(0.12)
	sfx("fuego", -4.0)
	var from := mouth(ign)
	var far2 := cb.clamp_in(from + (body(bur) - from).normalized() * 130.0 + Vector2(0, 22))
	fx3.ascua(ign, null, 0.5, mundo.to3(far2) + Vector3(0, 0.15, 0))
	await wait(0.3)
	cb.dodge(fB, 1.0)
	fx3.polvo(bur)
	fx.pop_text(body(bur) + Vector2(0, -30), "¡Esquivó!", Color("#c8ecff"))
	await wait(0.4)
	shake = 3.0
	await wait(0.8)
	# 2. Burbujo dispara tres burbujas que persiguen a Ignito
	ui.banner("Burbuja", "der", Color("#3a88d8"))
	fB.busy = 0.75
	cb.face(fB)
	bur.play("disparar", true, 10.0)
	await wait(0.2)
	for i in 3:
		sfx("burbuja", -7.0)
		fx3.burbuja(bur, ign, 0.5, 0.5 + i * 0.3, 0.78 - i * 0.1)
		_hit_later(ign, fI, fB, 3 if i < 2 else 4, "izq", 0.5)
		await wait(0.13)
	await wait(1.1)
	# 3. Zarpazo: Ignito se lanza encima
	ui.use(0)
	ui.banner("Zarpazo", "izq", Color("#a8865a"))
	fx3.polvo(ign, 5)
	await cb.dash_to(fI, 24.0, 360.0)
	ign.play("atacar", true, 16.0)
	sfx("zarpazo", -4.0)
	await wait(0.06)
	fx3.zarpazo(ign, bur)
	await wait(0.08)
	hit_actor(bur, 7, "der")
	await hitstop(0.07)
	cb.knock(fB, fI, 280.0, 0.45)
	fx3.polvo(bur, 6)
	fI.busy = 0.35
	await wait(1.2)
	# 4. Chorro de Burbujo... ¡esquiva perfecta de Ignito en cámara lenta!
	ui.banner("Chorro", "der", Color("#3a88d8"))
	fB.busy = 1.4
	cb.face(fB)
	bur.play("disparar", true, 7.0)
	await wait(0.25)
	sfx("chorro", -5.0)
	var miss_at := mundo.to3(cb.clamp_in(ign.position + Vector2(-34, 30))) + Vector3(0, 0.1, 0)
	fx3.chorro(bur, null, 0.95, miss_at)
	await wait(0.04)
	Engine.time_scale = 0.3 * VEL
	ui.use(-1)
	cb.dodge(fI, -1.0, 0.3)
	fx3.polvo(ign, 6)
	ui.flash(Color(0.75, 0.9, 1.0), 0.35)
	fx.pop_text(body(ign) + Vector2(0, -36), "¡Esquiva perfecta!", Color("#c8ecff"), true)
	await wait(0.17)
	Engine.time_scale = VEL
	await wait(0.3)
	# contraataque inmediato: Ascua que sí acierta
	ui.use(1)
	ui.banner("Ascua", "izq", Color("#e8501e"))
	fI.busy = 0.6
	cb.face(fI)
	ign.play("disparar", true, 14.0)
	await wait(0.08)
	sfx("fuego", -4.0)
	await fx3.ascua(ign, bur, 0.32)
	hit_actor(bur, 8, "der")
	await hitstop(0.06)
	cb.knock(fB, fI, 190.0, 0.3)
	await wait(1.1)
	# 5. Chorro que acierta: muy eficaz contra Fuego
	ui.banner("Chorro", "der", Color("#3a88d8"))
	fB.busy = 1.4
	cb.face(fB)
	bur.play("disparar", true, 7.0)
	await wait(0.25)
	sfx("chorro", -5.0)
	fx3.chorro(bur, ign, 0.9)
	fI.busy = 1.0
	await wait(0.18)
	hit_actor(ign, 12, "izq")
	await hitstop(0.05)
	await wait(0.25)
	fx.pop_text(body(ign) + Vector2(0, -46), "¡Es muy eficaz!", Color("#ffd040"), true)
	ign.flash = 1.0
	shake = 4.0
	await wait(0.4)
	cb.knock(fI, fB, 220.0, 0.35)
	fx3.polvo(ign, 6)
	await wait(0.9)
	# 6. Ignito se enciende (Aura ígnea) y remata con Colmillo ígneo
	ui.use(3)
	ui.banner("Aura ígnea", "izq", Color("#f08a2c"))
	fI.busy = 1.3
	fx3.aura(ign, 1.3)
	sfx("fuego", -6.0)
	_hops(ign, 2, 12.0)
	fx.pop_text(body(ign) + Vector2(0, -36), "¡Ataque sube!", Color("#ff9a2a"))
	await wait(1.3)
	ui.use(2)
	ui.banner("Colmillo ígneo", "izq", Color("#c8402a"))
	fx3.polvo(ign, 6)
	await cb.dash_to(fI, 24.0, 420.0)
	ign.play("atacar", true, 16.0)
	sfx("zarpazo", -3.0)
	await wait(0.04)
	fx3.colmillo(ign, bur)
	await wait(0.13)
	ui.flash(Color(1, 0.85, 0.6), 0.25)
	hit_actor(bur, 18, "der")
	kick(1.4)
	await hitstop(0.12)
	Engine.time_scale = 0.4 * VEL
	fx.pop_text(body(bur) + Vector2(0, -40), "¡Golpe crítico!", Color("#ff9a2a"))
	cb.knock(fB, fI, 320.0, 3.0)
	fI.busy = 0.8
	await wait(0.3)
	Engine.time_scale = VEL
	await wait(0.2)
	fB.down = true
	fx3.polvo(bur, 9)
	bur.play("caer", true, 7.0)
	sfx("caer", -5.0)
	await wait(0.9)
	cb.on = false
	var th := create_tween()
	th.tween_property(ui, "moves_on", 0.0, 0.3)
	ign.play("reposo")
	ign.view = "lado" if bur.position.x > ign.position.x else "izq"
	await ui.say("", "¡Burbujo se debilitó!", 0.6)
	await ui.close_dialog()
	cam_fight = false
	cam_to(arena_c + Vector2(0, -0.6), 2.0)
	# vuelve a su esfera
	fx3.liberar(bur)
	var fade := create_tween()
	fade.tween_property(bur, "appear", 0.0, 0.4)
	await wait(0.5)
	bur.faded = true
	# Ignito vuelve junto a su entrenador
	await ign.walk([Vector2(10.6, 11.0)], 110.0, "correr")
	ign.face("lado")
	# victoria
	play_music("victoria")
	_hops(ign, 3, 16.0)
	P.face("frente")
	P.play("animar", false, 4.0)
	A.nino.play("animar", false, 5.0)
	fx.pop_text(body(ign) + Vector2(0, -36), "+62 EXP", Color("#a8f080"), false)
	ui.show_big("¡VICTORIA!", Color("#a8f080"), 1.8)
	await wait(2.0)
	var t2 := create_tween()
	t2.tween_property(ui, "hp_on", 0.0, 0.3)
	t2.parallel().tween_property(ui, "moves_on", 0.0, 0.3)
	ui.bars_target = 0.0
	arena_visible = false
	P.play("reposo")
	P.face("lado")
	A.nino.play("reposo")
	await wait(0.4)
	await tom.walk([Vector2(16.2, 10.8)], 60.0)
	tom.face("izq")
	await ui.say("Tomás", "¡Qué combate! Tu Ignito es increíble. ¡Hiedra te espera en el gimnasio!")
	await ui.close_dialog()
	# cierre
	cam_to(Vector2(14.5, 6.5), 0.8)
	await wait(1.6)
	ui.title = {"t": 0.0, "dur": 4.6, "lines": ["ÁNIMA · REGIÓN ALBA", "Prueba de estilo 5 · Godot 4 + Blender", "Villa Musgo y un combate, sin intervención: todo guionado"]}
	await wait(3.6)
	var f2 := create_tween()
	f2.tween_property(ui, "fade_a", 1.0, 1.0)
	await wait(1.3)
	if medidor:
		Engine.time_scale = 1.0
		medidor.mostrar_resumen()
		if OS.get_environment("MEDIR") != "":
			print("RESUMEN ", medidor.resumen())
			get_tree().quit()
		return
	get_tree().quit()

func _spectate(a: Actor, pts: Array, v := "frente") -> void:
	await wait(0.2)
	await a.walk(pts, 55.0)
	a.face(v)
	a.set_meta("fan", true)

func _release(a: Actor) -> void:
	sfx("aparece", -5.0)
	ui.flash(Color.WHITE, 0.35)
	a.faded = false
	fx3.liberar(a)
	a.flash = 1.0
	var tw := create_tween()
	tw.tween_property(a, "appear", 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await wait(0.4)

func _hops(a: Actor, n: int, h: float) -> void:
	for i in n:
		var tw := create_tween()
		tw.tween_property(a, "hop", h, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(a, "hop", 0.0, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		await tw.finished
		await wait(0.08)


# ---------------------------------------------------------------- laboratorio de tirones
## Lanza cada parte de los ataques por separado, 3 veces cada una, y mide el cuadro más lento
## que viene después. Así se ve en el celular qué parte exacta da el tirón.
func _medir(f: Callable) -> float:
	await Engine.get_main_loop().process_frame
	var ult := Time.get_ticks_usec()
	f.call()
	var peor := 0.0
	for i in 25:
		await Engine.get_main_loop().process_frame
		var ahora := Time.get_ticks_usec()
		peor = maxf(peor, (ahora - ult) / 1000.0)
		ult = ahora
	return peor

func laboratorio() -> void:
	if medidor:
		medidor.fase = "laboratorio"
	var P: Actor = A.player
	var tom: Actor = A.tomas
	_stop_wander(A.nino)
	_stop_wander(A.chica)
	P.at(Vector2(9.3, 10.8)); P.face("lado")
	tom.at(Vector2(19.7, 10.8)); tom.face("izq")
	cam.position = (arena_c + Vector2(0, -0.6)) * T
	cam_to(arena_c + Vector2(0, -0.6))
	arena_visible = true
	ign = actor("ignito", "animas", "ignito", Vector2(12.4, 11.0), "lado")
	fx3.cola(ign)
	bur = actor("burbujo", "animas", "burbujo", Vector2(16.6, 11.0), "izq")
	play_music("combate")
	await fx3.precalentar()   # igual que en la escena normal (antes el laboratorio se lo saltaba)
	ui.set_hp("izq", "IGNITO", 7, 26, 26, Color("#f08a2c"))
	ui.set_hp("der", "BURBUJO", 6, 25, 25, Color("#5a9ee0"))
	var lbl := Label.new()
	lbl.position = Vector2(40, 90)
	lbl.add_theme_font_size_override("font_size", 30)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lbl.add_theme_constant_override("outline_size", 8)
	var caja := StyleBoxFlat.new()
	caja.bg_color = Color(0.04, 0.06, 0.1, 0.82)
	caja.set_content_margin_all(18)
	caja.set_corner_radius_all(10)
	lbl.add_theme_stylebox_override("normal", caja)
	var capa := CanvasLayer.new()
	capa.layer = 11
	capa.add_child(lbl)
	add_child(capa)
	await wait(2.0)
	var miss := mundo.to3(ign.position + Vector2(-30, 30)) + Vector3(0, 0.1, 0)
	var pruebas := [
		["nada (referencia)", func(): pass],
		["sonido «chorro»", func(): sfx("chorro", -5.0)],
		["Burbujo: pose de disparo", func(): bur.play("disparar", true, 7.0)],
		["chorro completo", func(): fx3.chorro(bur, ign, 0.9)],
		["chorro: solo la estela", func(): fx3.chorro(bur, ign, 0.9, Vector3.ZERO, ["cinta"])],
		["chorro: solo las gotas", func(): fx3.chorro(bur, ign, 0.9, Vector3.ZERO, ["gotas"])],
		["chorro: solo los brillos", func(): fx3.chorro(bur, ign, 0.9, Vector3.ZERO, ["brillo"])],
		["chorro: solo la luz", func(): fx3.chorro(bur, ign, 0.9, Vector3.ZERO, ["luz"])],
		["chorro: nada visible", func(): fx3.chorro(bur, ign, 0.9, Vector3.ZERO, [])],
		["chorro que falla (al suelo)", func(): fx3.chorro(bur, null, 0.9, miss)],
		["cámara lenta", func():
			Engine.time_scale = 0.3 * VEL
			get_tree().create_timer(0.17, true, false, true).timeout.connect(func(): Engine.time_scale = VEL)],
		["destello de pantalla", func(): ui.flash(Color(0.75, 0.9, 1.0), 0.35)],
		["texto «¡Esquiva perfecta!»", func(): fx.pop_text(body(ign) + Vector2(0, -36), "¡Esquiva perfecta!", Color("#c8ecff"), true)],
		["golpe a Ignito", func(): hit_actor(ign, 0, "izq")],
		["zarpazo", func(): fx3.zarpazo(ign, bur)],
		["ascua", func(): fx3.ascua(ign, bur, 0.32)],
		["polvo", func(): fx3.polvo(bur, 6)],
	]
	var lineas := ["LABORATORIO DE TIRONES · cuadro más lento tras cada prueba (ms)", "(normal: 16-17 ms; un tirón: más de 70)", ""]
	for pr in pruebas:
		var vals := []
		for k in 3:
			lbl.text = "\n".join(lineas + ["Probando: %s (%d de 3)…" % [pr[0], k + 1]])
			var ms: float = await _medir(pr[1])
			vals.append(ms)
			await wait(1.3)
		var marca := "   ← TIRÓN" if vals.max() > 60.0 else ""
		lineas.append("%s:  %s%s" % [pr[0], "  ".join(vals.map(func(v): return "%.0f" % v)), marca])
		print("LAB ", lineas[-1])
	lineas.append("")
	lineas.append("Listo. Mándame una foto de esta pantalla.")
	lbl.text = "\n".join(lineas)
	if OS.get_environment("SALTAR") == "laboratorio":
		get_tree().quit()

## Lo llama fx3.precalentar(): textos de combate dibujados una vez fuera de la pantalla, porque la
## primera vez daban tirón (laboratorio 5g: 187 ms con «¡Esquiva perfecta!»).
func _precalentar_textos() -> void:
	fx.pop_text(Vector2(-400, -400), "¡Esquiva perfecta! ¡Esquivó! 0123456789", Color("#c8ecff"), true)
	fx.pop_text(Vector2(-400, -300), "¡Ataque sube! ¡Muy eficaz! 0123456789", Color.WHITE)

# ---------------------------------------------------------------- galería de ataques (prueba 6)
var atq: Ataques
var jugar: Jugar
var _cartel: Label
var _cartel_sub: Label

## Golpe genérico de los ataques nuevos: lo decide quien arma la escena (aquí, solo el efecto).
func al_golpear(src: Actor, dst: Actor) -> void:
	if src.has_meta("vida"):   # ánimas de la gente entrenando o en combates de práctica (vida.gd): solo el efecto
		dst.flash = 1.0
		return
	if jugar and jugar.activo:
		jugar.golpe(src, dst)
		return
	dst.flash = 1.0
	dst.play("golpe", true, 6.0)
	var dir := 1.0 if dst.position.x > src.position.x else -1.0
	var tw := create_tween()
	tw.tween_property(dst, "slide", dst.slide + Vector2(8 * dir, 0), 0.07)
	tw.tween_property(dst, "slide", Vector2.ZERO, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if shake < 5.0:
		shake = 5.0
	fx.pop_text(body(dst) + Vector2(0, -22), str(rng.randi_range(6, 16)), Color("#fff4f0"))
	sfx("golpe", -6.0)

func _carteles() -> void:
	var capa := CanvasLayer.new()
	capa.layer = 11
	add_child(capa)
	var caja := StyleBoxFlat.new()
	caja.bg_color = Color(0.04, 0.06, 0.1, 0.8)
	caja.set_content_margin_all(20)
	caja.set_corner_radius_all(12)
	caja.border_color = Color(1, 0.86, 0.5, 0.7)
	caja.set_border_width_all(2)
	var v := VBoxContainer.new()
	v.position = Vector2(60, 70)
	capa.add_child(v)
	_cartel = Label.new()
	_cartel.add_theme_font_size_override("font_size", 46)
	_cartel.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	_cartel.add_theme_stylebox_override("normal", caja)
	v.add_child(_cartel)
	_cartel_sub = Label.new()
	_cartel_sub.add_theme_font_size_override("font_size", 28)
	_cartel_sub.add_theme_color_override("font_color", Color.WHITE)
	_cartel_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_cartel_sub.add_theme_constant_override("outline_size", 8)
	v.add_child(_cartel_sub)

func galeria() -> void:
	if medidor:
		medidor.fase = "combate"
	var P: Actor = A.player
	var tom: Actor = A.tomas
	_stop_wander(A.nino)
	_stop_wander(A.chica)
	P.at(Vector2(9.3, 10.8)); P.face("lado")
	tom.at(Vector2(19.7, 10.8)); tom.face("izq")
	cam.position = (arena_c + Vector2(0, -0.6)) * T
	cam_to(arena_c + Vector2(0, -0.6))
	arena_visible = true
	ign = actor("ignito", "animas", "ignito", Vector2(12.4, 11.0), "lado")
	fx3.cola(ign)
	bur = actor("burbujo", "animas", "burbujo", Vector2(16.6, 11.0), "izq")
	atq = Ataques.new(fx3, self)
	mundo.dist = 17.5   # más cerca que en el video: los efectos se ven mejor
	play_music("combate")
	var cb3 := mundo.cam3.global_transform.basis
	var piezas: Array = []
	atq.precalentar(mundo.cam3.global_position - cb3.z * 12.0, piezas)
	await fx3.precalentar()
	for pz in piezas:
		fx3._fin(pz)
	_carteles()
	if OS.get_environment("SOLO") == "":
		ui.title = {"t": 0.0, "dur": 3.4, "lines": ["GALERÍA DE ATAQUES", "Prueba 7 · formas distintas para cada ataque", "Bumerán, remolinos, rayos, lluvia, meteoros, raíces…"]}
		await wait(3.6)
	# [nombre, tipo, forma, quién ataca (i = Ignito, b = Burbujo), sonido, ataque]
	var lista := [
		["Ascua", "Fuego", "Proyectil: bola de fuego que explota", "i", "fuego", func(s, d): fx3.ascua(s, d, 0.4); _tarde(s, d, 0.4)],
		["Burbuja", "Agua", "Proyectil en arco que revienta", "b", "burbuja", func(s, d): fx3.burbuja(s, d); _tarde(s, d, 0.55)],
		["Chorro", "Agua", "Rayo continuo", "b", "chorro", func(s, d): fx3.chorro(s, d, 0.9); _tarde(s, d, 0.5)],
		["Zarpazo", "Normal", "Cuerpo a cuerpo: tres tajos", "i", "zarpazo", func(s, d): fx3.zarpazo(s, d); _tarde(s, d, 0.1)],
		["Colmillo Ígneo", "Fuego", "Mordida: mandíbulas de fuego", "i", "fuego", func(s, d): fx3.colmillo(s, d); _tarde(s, d, 0.15)],
		["Anillo Ígneo", "Fuego", "Aura sobre sí mismo (sube el ataque)", "i", "fuego", func(s, d): fx3.aura(s)],
		["Hoja Filo", "Planta", "Bumerán: corta al ir y vuelve", "b", "lanzar", func(s, d): atq.hoja_filo(s, d)],
		["Tornado", "Viento", "Área: remolino que golpea varias veces", "i", "esquivar", func(s, d): atq.tornado(s, d)],
		["Remolino", "Agua", "Vórtice que arrastra al rival", "b", "chorro", func(s, d): atq.remolino(s, d)],
		["Rayo", "Eléctrico", "Desde el cielo: marca y relámpago", "i", "alerta", func(s, d): atq.rayo(s, d)],
		["Onda Estática", "Eléctrico", "Cadena: salta de un blanco a otro", "b", "alerta", func(s, d): atq.cadena(s, d)],
		["Lluvia de Brasas", "Fuego", "Lluvia sobre una zona", "i", "fuego", func(s, d): atq.lluvia_brasas(s, d)],
		["Terremoto", "Roca", "Onda por el suelo hasta el rival", "b", "caer", func(s, d): atq.terremoto(s, d)],
		["Avalancha", "Roca", "Meteoro: su sombra avisa dónde cae", "i", "caer", func(s, d): atq.meteoro(s, d)],
		["Látigo Cepa", "Planta", "Trampa: raíces brotan bajo el rival", "b", "zarpazo", func(s, d): atq.raices(s, d)],
		["Zumbido", "Bicho", "Enjambre que persigue y pica", "i", "esquivar", func(s, d): atq.enjambre(s, d)],
		["Bola Sombra", "Sombra", "Esfera lenta y pesada", "b", "lanzar", func(s, d): atq.bola_sombra(s, d)],
		["Psicorrayo", "Mente", "Runa bajo el rival y ondas mentales", "i", "aparece", func(s, d): atq.runa(s, d)],
		["Carga Brutal", "Normal", "Embestida: corre y arrolla", "i", "golpe", func(s, d): atq.embestida(s, d)],
		["Coraza", "Roca", "Escudo: placas de piedra alrededor", "b", "caer", func(s, d): atq.escudo(s)],
		["Gran Ola", "Agua", "Muro de agua que avanza", "b", "chorro", func(s, d): atq.ola(s, d)],
	]
	var solo := OS.get_environment("SOLO")
	if solo != "":
		lista = lista.filter(func(e): return e[0] in solo.split(","))
	var n := 0
	for e in lista:
		n += 1
		var s: Actor = ign if e[3] == "i" else bur
		var d: Actor = bur if e[3] == "i" else ign
		_cartel.text = "%s · %s" % [e[0], e[1]]
		_cartel_sub.text = "%s   (%d de %d)" % [e[2], n, lista.size()]
		if medidor:
			medidor.evento = e[0]
		await wait(0.55)
		s.play("disparar" if e[3] == "b" else "atacar", true, 9.0)
		sfx(e[4], -6.0)
		e[5].call(s, d)
		await wait(2.4)
	_cartel.text = "Fin de la galería"
	_cartel_sub.text = "Cuéntame cuáles te gustan y cuáles cambiarías."
	await wait(2.5)
	if medidor:
		medidor.mostrar_resumen()
	if OS.get_environment("SALTAR") == "galeria":
		get_tree().quit()

## para los ataques de la prueba 5, que no avisan cuándo golpean
func _tarde(s: Actor, d: Actor, t: float) -> void:
	await wait(t)
	al_golpear(s, d)

# ---------------------------------------------------------------- desfile de ánimas (prueba 6)
## Las 80 ánimas que ya tienen dibujos de PixelLab, de a 5: aparecen, atacan, disparan, reciben un
## golpe y celebran. Sirve para revisar que todas se vean bien en el mundo 3D.
func desfile() -> void:
	if medidor:
		medidor.fase = "pueblo"
	_stop_wander(A.nino)
	_stop_wander(A.chica)
	for k in ["player", "tomas", "nino", "chica", "abuela"]:
		A[k].faded = true
	var c := Vector2(14.6, 11.2)
	cam.position = (c + Vector2(0, -0.8)) * T
	cam_to(c + Vector2(0, -0.8))
	mundo.dist = 17.0
	var esp: Array = Arte.json("res://datos/especies.json")
	# primero las iniciales del juego actual y sus líneas
	var primero := ["tofu", "mistofa", "buppa", "parker", "ignito", "burbujo", "semillin"]
	esp.sort_custom(func(a, b):
		var ia := primero.find(a.k)
		var ib := primero.find(b.k)
		if ia >= 0 or ib >= 0:
			return (ia if ia >= 0 else 99) < (ib if ib >= 0 else 99)
		return a.n < b.n)
	await fx3.precalentar()
	var capa := CanvasLayer.new()
	capa.layer = 11
	add_child(capa)
	var slots: Array = []
	for i in 5:
		var p := Vector2(10.6 + i * 2.0, c.y)
		var a := actor("desfile%d" % i, "animas", "ignito", p, "frente")
		a.faded = true
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 30)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		l.add_theme_constant_override("outline_size", 9)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(320, 0)
		capa.add_child(l)
		slots.append([a, l, p])
	ui.title = {"t": 0.0, "dur": 3.4, "lines": ["DESFILE DE ÁNIMAS", "Prueba 7 · las %d ánimas con dibujo, en el mundo 3D" % esp.size(), "Reposo, ataque, disparo, golpe y celebración"]}
	await wait(3.0)
	var g := 0
	while g * 5 < esp.size():
		var grupo := esp.slice(g * 5, g * 5 + 5)
		for i in 5:
			var a: Actor = slots[i][0]
			var l: Label = slots[i][1]
			if i >= grupo.size():
				a.faded = true
				l.text = ""
				continue
			var e: Dictionary = grupo[i]
			a.setup("animas", e.k)
			a._frames = {}
			a.view = "frente"
			a.play("reposo")
			a.appear = 0.0
			a.faded = false
			l.text = "%s\n%s" % [e.n, " / ".join(e.t)]
			l.add_theme_color_override("font_color", Color(e.c[0]).lightened(0.35))
			var sp := mundo.cam3.unproject_position(mundo.to3(slots[i][2]))
			l.position = sp + Vector2(-160, 26)
			# en el video se graba a 1920×1080; la etiqueta va en coordenadas de pantalla
		for i in grupo.size():
			_release(slots[i][0])
			await wait(0.12)
		if medidor:
			medidor.evento = "grupo %d" % (g + 1)
		await wait(0.9)
		for i in grupo.size():
			var a: Actor = slots[i][0]
			a.play("atacar", true, 11.0)
			await wait(0.08)
		await wait(0.9)
		for i in grupo.size():
			var a: Actor = slots[i][0]
			a.view = "lado" if i < 2 else ("izq" if i > 2 else "frente")
			a.play("disparar", true, 10.0)
		await wait(0.8)
		for i in grupo.size():
			var a: Actor = slots[i][0]
			a.view = "frente"
			a.flash = 1.0
			a.play("golpe", true, 6.0)
		await wait(0.6)
		for i in grupo.size():
			_hops(slots[i][0], 2, 14.0)
		await wait(1.0)
		for i in grupo.size():
			var a: Actor = slots[i][0]
			create_tween().tween_property(a, "appear", 0.0, 0.25)
		await wait(0.35)
		g += 1
	for s in slots:
		s[1].text = ""
	ui.title = {"t": 0.0, "dur": 3.0, "lines": ["FIN DEL DESFILE", "Cuéntame qué ánima se ve mal o te gustaría cambiar", ""]}
	await wait(3.2)
	if medidor:
		medidor.mostrar_resumen()
	if OS.get_environment("SALTAR") == "desfile":
		get_tree().quit()

## Golpe de zona: solo pega si el ánima sigue dentro (se puede escapar saliendo a tiempo).
func al_golpear_zona(src: Actor, dst: Actor, c: Vector3, r: float) -> bool:
	if src.has_meta("vida"):
		dst.flash = 1.0
		return true
	if jugar and jugar.activo:
		return jugar.golpe_zona(src, dst, c, r)
	al_golpear(src, dst)
	return true
