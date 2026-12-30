extends Node2D
## Prueba de Ánima en Godot: Villa Musgo y un combate, contados como una escena guionada
## para grabarla en video (Godot «Movie Maker»). Personajes y ánimas: dibujos de PixelLab (las poses
## que faltaban, hechas en Blender desde esos dibujos); pueblo: Blender; ataques: dibujados por código (atk.gd).

const T := Vector2(32, 20)

var world: Node2D
var ysort: Node2D
var fx: Fx
var atk: Atk
var ui: UI
var cam: Camera2D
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
var sfx_players: Array = []
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 7
	L = Arte.json("res://datos/villa.json")
	world = Node2D.new()
	add_child(world)
	var ground := Sprite2D.new()
	ground.texture = Arte.tex("res://arte/suelo/villa.png")
	ground.centered = false
	ground.z_index = -10
	world.add_child(ground)
	arena = Node2D.new()
	arena.z_index = -5
	arena.draw.connect(_draw_arena)
	world.add_child(arena)
	ysort = Node2D.new()
	ysort.y_sort_enabled = true
	world.add_child(ysort)
	var meta: Dictionary = Arte.json("res://arte/props.json")
	for b in L.buildings:
		_prop(b.sprite, Vector2(b.x + b.w / 2.0, b.y + b.h), meta)
	for d in L.deco:
		_prop(d.k, Vector2(d.x, d.y), meta)
	var amb := Ambiente.new()
	amb.size = Vector2(L.w, L.h) * T
	world.add_child(amb)
	fx = Fx.new()
	world.add_child(fx)
	atk = Atk.new()
	atk.fx = fx
	world.add_child(atk)
	cam = Camera2D.new()
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(L.w * T.x)
	cam.limit_bottom = int(L.h * T.y)
	world.add_child(cam)
	cam.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = UI.new()
	layer.add_child(ui)
	ui.blip.connect(func(): sfx("blip", -14.0))
	music = AudioStreamPlayer.new()
	music.volume_db = -9.0
	add_child(music)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		sfx_players.append(p)
	_cast()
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
	A[name] = a
	return a

func _cast() -> void:
	actor("player", "gente", "player", Vector2(24.5, 20.15), "frente")
	actor("abuela", "gente", "abuela", Vector2(9.5, 15.9), "frente")
	actor("nino", "gente", "nino", Vector2(11.5, 8.7), "lado")
	actor("chica", "gente", "chica", Vector2(23.0, 14.5), "izq")
	actor("tomas", "gente", "tomas", Vector2(18.6, 10.6), "izq")

# ---------------------------------------------------------------- sonido
func sfx(name: String, db := -6.0) -> void:
	var path := "res://sonido/%s.wav" % name
	if not FileAccess.file_exists(path):
		return
	for p in sfx_players:
		if not p.playing:
			p.stream = _wav(path)
			p.volume_db = db
			p.play()
			return

var _wavs := {}
func _wav(path: String) -> AudioStream:
	if not _wavs.has(path):
		_wavs[path] = AudioStreamWAV.load_from_file(path)
	return _wavs[path]

func play_music(name: String) -> void:
	var path := "res://sonido/%s.wav" % name
	if not FileAccess.file_exists(path):
		return
	var w: AudioStreamWAV = _wav(path)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = int(w.get_length() * w.mix_rate)
	music.stream = w
	music.play()

# ---------------------------------------------------------------- cámara
func _process(dt: float) -> void:
	if cam_follow:
		cam_target = cam_follow.position + Vector2(0, -16)
	cam.position = cam.position.lerp(cam_target, 1.0 - exp(-cam_speed * dt))
	if shake > 0.0:
		shake = max(0.0, shake - dt * 18.0)
		cam.offset = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake
	else:
		cam.offset = Vector2.ZERO
	arena_on = move_toward(arena_on, 1.0 if arena_visible else 0.0, dt * 2.0)
	arena.queue_redraw()

var arena_visible := false

func _draw_arena() -> void:
	if arena_on <= 0.0:
		return
	var c := arena_c * T
	var rx := 150.0 * arena_on
	var ry := 50.0 * arena_on
	var n := 64
	var t := Time.get_ticks_msec() / 1000.0
	for i in n:
		if i % 2 == 0:
			continue
		var a0 := TAU * i / n + t * 0.15
		var p := c + Vector2(cos(a0) * rx, sin(a0) * ry)
		arena.draw_rect(Rect2(p.round(), Vector2(3, 2)), Color(1, 1, 1, 0.55 * arena_on))
	var pts := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		pts.append((c + Vector2(cos(a) * (rx - 6), sin(a) * (ry - 3))).round())
	arena.draw_polyline(pts, Color(1, 0.95, 0.7, 0.18 * arena_on), 1.0)
	arena.draw_line((c + Vector2(0, -ry + 6)).round(), (c + Vector2(0, ry - 6)).round(), Color(1, 1, 1, 0.22 * arena_on), 1.0)

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func cam_to(p: Vector2, spd := 3.0) -> void:
	cam_follow = null
	cam_target = p * T
	cam_speed = spd

# ---------------------------------------------------------------- guion
func director() -> void:
	var P: Actor = A.player
	var abu: Actor = A.abuela
	var nin: Actor = A.nino
	var chi: Actor = A.chica
	var tom: Actor = A.tomas
	play_music("pueblo")
	# Apertura: vista del gimnasio y paneo hacia el pueblo
	cam.position = Vector2(14.5, 5.0) * T
	cam_to(Vector2(14.5, 5.0))
	cam.reset_smoothing()
	ui.fade_a = 1.0
	var tw := create_tween()
	tw.tween_property(ui, "fade_a", 0.0, 1.2)
	ui.title = {"t": 0.0, "dur": 4.2, "lines": ["VILLA MUSGO", "Prueba de estilo 2 · Godot 4 + Blender", "Personajes de PixelLab · pueblo modelado en Blender"]}
	# los vecinos se mueven mientras tanto
	_wander(nin, [Vector2(11.5, 8.7), Vector2(9.5, 8.7), Vector2(9.5, 7.6), Vector2(12.5, 7.6), Vector2(12.5, 8.7)], 40.0)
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
	await P.walk([Vector2(24.5, 20.7), Vector2(14.6, 20.7), Vector2(14.6, 15.9)])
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
	await nin.walk([Vector2(13.1, 8.8)], 60.0, "caminar")
	nin.face("lado")
	P.face("izq")
	await wait(0.2)
	nin.face("frente")
	nin.play("animar", false, 4.0)
	await ui.say("Leo", "¡Cuando sea mayor quiero ser líder de gimnasio!")
	nin.play("reposo")
	nin.face("lado")
	await ui.close_dialog()
	_wander(nin, [Vector2(13.1, 8.8), Vector2(10.5, 8.8), Vector2(10.5, 7.6), Vector2(12.0, 7.6)], 40.0)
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

func _wander(a: Actor, pts: Array, spd: float) -> void:
	a.set_meta("wander", true)
	var i := 0
	while a.get_meta("wander", false):
		await a.walk([pts[i % pts.size()]], spd)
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
	return a.position + Vector2(22 if right else -22, -30) + a.slide

func body(a: Actor) -> Vector2:
	return a.position + Vector2(0, -26) + a.slide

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

func battle() -> void:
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
	P.walk([Vector2(14.0, 10.8), Vector2(10.2, 10.8)], 80.0)
	await tom.walk([Vector2(15.4, 10.8), Vector2(18.8, 10.8)], 80.0)
	await wait(0.4)
	P.face("lado")
	tom.face("izq")
	arena_visible = true
	await wait(0.7)
	# lanzan sus esferas
	ign = actor("ignito", "animas", "ignito", Vector2(12.4, 11.0), "lado")
	ign.appear = 0.0
	ign.faded = true
	ign.fx_ref = fx
	bur = actor("burbujo", "animas", "burbujo", Vector2(16.6, 11.0), "izq")
	bur.appear = 0.0
	bur.faded = true
	P.play("lanzar", true, 9.0)
	await wait(0.25)
	sfx("lanzar", -6.0)
	await fx.shoot("esfera", P.position + Vector2(8, -36), ign.position + Vector2(0, -6), 0.5, 22.0)
	await _release(ign)
	await ui.say("", "¡Adelante, Ignito!", 0.5)
	await ui.close_dialog()
	tom.play("lanzar", true, 9.0)
	await wait(0.25)
	sfx("lanzar", -6.0)
	await fx.shoot("esfera", tom.position + Vector2(-8, -36), bur.position + Vector2(0, -6), 0.5, 22.0)
	await _release(bur)
	ui.set_hp("izq", "IGNITO", 7, 26, 26, Color("#f08a2c"))
	ui.set_hp("der", "BURBUJO", 6, 25, 25, Color("#5a9ee0"))
	var tw := create_tween()
	tw.tween_property(ui, "hp_on", 1.0, 0.35)
	await wait(0.6)
	# 1. Ignito: Zarpazo
	ui.banner("Zarpazo", "izq", Color("#c86a3a"))
	await ign.walk([Vector2(15.3, 11.0)], 170.0, "correr")
	sfx("zarpazo", -4.0)
	ign.play("atacar", true, 14.0)
	await wait(0.18)
	atk.zarpazo(body(bur) + Vector2(-2, 0), true)
	hit_actor(bur, 7, "der")
	await wait(0.35)
	await ign.walk([Vector2(12.4, 11.0)], 150.0, "correr")
	ign.face("lado")
	await wait(0.35)
	# 2. Burbujo: Burbuja
	ui.banner("Burbuja", "der", Color("#3a88d8"))
	bur.play("disparar", true, 8.0)
	await wait(0.3)
	for i in 3:
		sfx("burbuja", -7.0)
		atk.burbuja(mouth(bur) + Vector2(0, i * 3 - 3), body(ign) + Vector2(0, i * 5 - 5), 0.6, 10.0 + i * 6, 9.0 - i * 1.5)
		await wait(0.16)
	await wait(0.4)
	hit_actor(ign, 6, "izq")
	await wait(0.8)
	# 3. Ignito: Ascua — Burbujo la esquiva de un salto
	ui.banner("Ascua", "izq", Color("#e8501e"))
	ign.play("disparar", true, 9.0)
	await wait(0.32)
	sfx("fuego", -4.0)
	atk.ascua(mouth(ign), body(bur) + Vector2(40, 6), 0.55, 4.0)
	await wait(0.22)
	var j := create_tween()
	j.tween_property(bur, "hop", 26.0, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	j.tween_property(bur, "hop", 0.0, 0.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await wait(0.3)
	atk.estallido_fuego(body(bur) + Vector2(40, 22), 6, 0.9)
	fx.pop_text(body(bur) + Vector2(0, -34), "¡Esquivó!", Color("#c8ecff"))
	sfx("esquivar", -6.0)
	await wait(0.9)
	# 4. Burbujo: Chorro (muy eficaz contra Fuego)
	ui.banner("Chorro", "der", Color("#3a88d8"))
	bur.play("disparar", true, 6.0)
	await wait(0.35)
	sfx("chorro", -5.0)
	atk.chorro(mouth(bur), body(ign) + Vector2(2, 0), 1.0)
	await wait(0.25)
	hit_actor(ign, 13, "izq")
	await wait(0.25)
	ign.flash = 1.0
	shake = 4.0
	await wait(0.4)
	fx.pop_text(body(ign) + Vector2(0, -46), "¡Es muy eficaz!", Color("#ffd040"), true)
	await wait(1.0)
	# 5. Ignito se enciende y remata con Colmillo ígneo
	atk.aura(body(ign) + Vector2(0, 22), 1.6)
	sfx("fuego", -6.0)
	_hops(ign, 2, 14.0)
	await ui.say("", "¡Ignito se enciende! Su cola arde con fuerza.", 0.4)
	await ui.close_dialog()
	ui.banner("Colmillo ígneo", "izq", Color("#e8501e"))
	await ign.walk([Vector2(15.2, 11.0)], 210.0, "correr")
	sfx("zarpazo", -3.0)
	ign.play("atacar", true, 14.0)
	await wait(0.17)
	atk.colmillo(body(bur))
	await wait(0.2)
	hit_actor(bur, 18, "der")
	fx.pop_text(body(bur) + Vector2(0, -40), "¡Golpe crítico!", Color("#ff9a2a"))
	await wait(0.5)
	bur.play("caer", true, 7.0)
	sfx("caer", -5.0)
	await wait(0.6)
	await ign.walk([Vector2(12.9, 11.0)], 120.0, "correr")
	ign.face("lado")
	await ui.say("", "¡Burbujo se debilitó!", 0.6)
	await ui.close_dialog()
	# vuelve a su esfera
	fx.sparkle(body(bur), 12, Color("#c8ecff"))
	var fade := create_tween()
	fade.tween_property(bur, "appear", 0.0, 0.4)
	await wait(0.5)
	bur.faded = true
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
	ui.title = {"t": 0.0, "dur": 4.6, "lines": ["ÁNIMA · REGIÓN ALBA", "Prueba de estilo 2 · Godot 4 + Blender", "Villa Musgo y un combate, sin intervención: todo guionado"]}
	await wait(3.6)
	var f2 := create_tween()
	f2.tween_property(ui, "fade_a", 1.0, 1.0)
	await wait(1.3)
	get_tree().quit()

func _spectate(a: Actor, pts: Array, v := "frente") -> void:
	await wait(0.2)
	await a.walk(pts, 55.0)
	a.face(v)
	a.set_meta("fan", true)

func _release(a: Actor) -> void:
	sfx("aparece", -5.0)
	ui.flash(Color.WHITE, 0.35)
	fx.ring(a.position + Vector2(0, -4), Color.WHITE, 2, 30, 0.4, 2.0)
	fx.sparkle(a.position + Vector2(0, -16), 14)
	a.faded = false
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
