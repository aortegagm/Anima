class_name Actor
extends Node2D
## Personaje o ánima: cuadros de Blender, sombra en el suelo, reposo con parpadeo y
## gestos lentos, caminata hacia puntos y acciones de una sola vez (lanzar, atacar…).

signal arrived
signal action_done

const T := Vector2(32, 20)   # casilla en pantalla

var folder := "gente"
var key := "player"
var anchor := Vector2(28, 67)
var view := "frente"
var action := "reposo"
var once := false
var fps := 8.0
var t := 0.0
var idle_t := 0.0
var next_blink := 3.0
var next_look := 8.0
var looking := 0.0
var look_side := 0
var speed := 58.0
var path: Array = []
var run_action := "caminar"
var hop := 0.0        # salto (px, hacia arriba)
var slide := Vector2.ZERO
var flash := 0.0
var shadow_w := 11.0
const INICIALES := ["tofu", "mistofa", "arcanya", "buppa", "buclon", "monteriz", "parker", "gatumbra", "umbrapanter", "ignito", "fogarzo", "burbujo", "marolo"]
var px_scale := 1.0   # ánimas a 3/4: con la cámara ×4, cada píxel del dibujo mide 3×3 en pantalla
var tam := 1.0        # tamaño de la especie: crece con cada evolución (datos/tamanos.json)
var estira := Vector2.ONE   # estirar y aplastar (poses de ataque), desde los pies
var empuje := Vector2.ZERO  # pequeño avance o retroceso al atacar (px)
var aura := Color(0, 0, 0, 0)   # halo bajo los pies (alfas: rojo)
var z_bias := 0.0           # desempate de profundidad: si dos quedan en el mismo lugar, no se mezclan sus dibujos
static var TAM := {}
var appear := 1.0     # 0..1 al salir de la esfera
var faded := false
var _frames := {}
var in3d := false          # se dibuja en el mundo 3D (mundo3d.gd); aquí solo el globito de emoción
var cur_tex: Texture2D = null
var fx_ref: Node = null   # para las chispas de la cola de Ignito
var _ember := 0.0
const TAIL := {"lado": Vector2(-22, -50), "izq": Vector2(22, -50), "frente": Vector2(9, -48), "espalda": Vector2(4, -42)}
var rng := RandomNumberGenerator.new()
static var flash_mat: ShaderMaterial

func setup(f: String, k: String) -> Actor:
	_frames = {}
	folder = f
	key = k
	# cuadros de PixelLab: personas 64×64 (pies en la fila 62), ánimas 80×80
	anchor = Vector2(32, 62) if f == "gente" else (Vector2(40, 70) if k == "ignito" else Vector2(40, 66))
	if TAM.is_empty():
		TAM = JSON.parse_string(FileAccess.get_file_as_string("res://datos/tamanos.json"))
	tam = 1.0 if f == "gente" else float(TAM.get(k, 0.88))
	if k in INICIALES:   # las iniciales y sus evoluciones, algo más chicas (pedido de Alejandro)
		tam *= 0.88
	px_scale = 1.0 if f == "gente" else 0.75 * tam
	shadow_w = 10.0 if f == "gente" else (13.0 if k == "ignito" else 14.0)
	if f == "animas" and k != "ignito" and k != "burbujo":
		_pies()
	rng.seed = hash(k)
	next_blink = rng.randf_range(1.5, 4.0)
	next_look = rng.randf_range(5.0, 9.0)
	if flash_mat == null:
		var sh := Shader.new()
		sh.code = "shader_type canvas_item; uniform float flash = 0.0; void fragment(){ vec4 c = texture(TEXTURE, UV) * COLOR; COLOR = vec4(mix(c.rgb, vec3(1.0), flash), c.a); }"
		flash_mat = ShaderMaterial.new()
		flash_mat.shader = sh
	return self

## Para las ánimas de las tiras: los pies en la fila más baja con dibujo, y la sombra según su ancho.
func _pies() -> void:
	_frames = {}
	var fr := frames("reposo", "frente")
	if fr.is_empty():
		return
	var img: Image = fr[0].get_image()
	var h := img.get_height()
	var w := img.get_width()
	var minx := w
	var maxx := 0
	for y in range(h - 1, -1, -1):
		var fila := false
		for x in w:
			if img.get_pixel(x, y).a > 0.5:
				fila = true
				if y > h - 30:
					minx = mini(minx, x)
					maxx = maxi(maxx, x)
		if fila and anchor.y == 66.0:
			anchor = Vector2(w / 2.0, y - 1)
		if fila and y < h - 30:
			break
	if maxx > minx:
		shadow_w = clampf((maxx - minx) * 0.32, 8.0, 22.0)

func tile(p: Vector2) -> Vector2:
	return p * T

func at(p: Vector2) -> Actor:
	position = tile(p)
	return self

func frames(act: String, v: String) -> Array:
	var k := act + "_" + v
	if not _frames.has(k):
		_frames[k] = Arte.frames(folder, key, act, v)
	return _frames[k]

func play(act: String, play_once := false, f := 8.0) -> void:
	action = act
	once = play_once
	fps = f
	t = 0.0

func play_wait(act: String, f := 10.0) -> void:
	play(act, true, f)
	await action_done

func face(v: String) -> void:
	view = v

func face_to(p: Vector2) -> void:
	var d := p - position
	if abs(d.x) > abs(d.y):
		view = "lado" if d.x > 0 else "izq"
	else:
		view = "frente" if d.y > 0 else "espalda"

func walk(points: Array, spd := 58.0, act := "caminar") -> void:
	path = []
	for p in points:
		path.append(tile(p))
	speed = spd
	run_action = act
	if path.size() > 0:
		await arrived

func _process(delta: float) -> void:
	t += delta
	if path.size() > 0:
		var target: Vector2 = path[0]
		var d := target - position
		var step := speed * delta
		if d.length() <= step:
			position = target
			path.pop_front()
			if path.is_empty():
				action = "reposo"
				t = 0.0
				arrived.emit()
		else:
			position += d.normalized() * step
			if abs(d.x) > abs(d.y) * 0.8:
				view = "lado" if d.x > 0 else "izq"
			else:
				view = "frente" if d.y > 0 else "espalda"
			if action != run_action:
				action = run_action
				t = 0.0
			fps = speed / 6.5
	if flash > 0.0:
		flash = max(0.0, flash - delta * 4.0)
	if fx_ref and not faded and appear >= 1.0 and action != "caer":
		_ember -= delta
		if _ember <= 0.0:
			_ember = 0.07
			var tip: Vector2 = position + TAIL.get(view, Vector2(0, -60)) * px_scale + Vector2(0, -hop) + slide
			fx_ref.p_add(tip + Vector2(rng.randf_range(-3, 3), 0), Vector2(rng.randf_range(-6, 6), rng.randf_range(-34, -18)), rng.randf_range(0.25, 0.5), Fx.FIRE[rng.randi() % 3], rng.randf_range(1, 2), -10, "fuego")
	if action == "reposo":
		idle_t += delta
	if in3d:
		cur_tex = current_texture()
	queue_redraw()

func current_texture() -> Texture2D:
	var act := action
	var v := view
	var fr := frames(act, v)
	if fr.is_empty():
		fr = frames("reposo", v)
		if fr.is_empty():
			return null
	var n := fr.size()
	var i := int(t * fps)
	if once:
		if i >= n:
			once = false
			action_done.emit()
			if act != "caer":
				action = "reposo"
				t = 0.0
			i = n - 1
			return fr[i]
		return fr[i]
	if act == "reposo":
		# quieto: cuadro 0; parpadeo cada pocos segundos; de vez en cuando mira a un lado
		if folder == "gente":
			if idle_t > next_look and idle_t < next_look + 1.6:
				var lf := frames("mirar", v)
				if lf.size() == 2 and v == "frente":
					return lf[look_side]
			elif idle_t >= next_look + 1.6:
				next_look = idle_t + rng.randf_range(7.0, 11.0)
				look_side = 1 - look_side
			if fmod(idle_t, 100.0) > next_blink and fmod(idle_t, 100.0) < next_blink + 0.12:
				var bf := frames("parpadeo", v)
				if bf.size() > 0:
					return bf[0]
			elif idle_t > next_blink + 0.12:
				next_blink = idle_t + rng.randf_range(2.8, 4.8)
			return fr[0]
		else:
			# ánimas: los 5 cuadros de respiración de PixelLab, lentos
			var rf := frames("respirar", v)
			if rf.size() > 0:
				return rf[int(t * 6.0) % rf.size()]
			return fr[0]
	return fr[i % n]

var emote := ""
var emote_t := 0.0
var cabeza := Vector2.INF
var sin_suavizar := false   # mientras salta un borde: la altura la lleva el salto (sin la caída suavizada del terreno)   # en 3D: la cabeza en pantalla (mundo3d.gd la pone cada cuadro)

## dónde va lo de arriba de la cabeza, en coordenadas de este nodo (x, y del borde de arriba)
func _sobre_cabeza(extra: float) -> Vector2:
	if in3d and cabeza != Vector2.INF:
		var q := get_global_transform().affine_inverse() * cabeza
		return Vector2(roundf(q.x), q.y + extra)
	return Vector2(0, -anchor.y * px_scale + extra - hop)

func show_emote(s: String, dur := 1.2) -> void:
	emote = s
	emote_t = dur

func _draw_emote() -> void:
	if emote == "" or emote_t <= 0.0:
		return
	var sc := _sobre_cabeza(6.0)
	var top := sc.y
	var pop := minf(1.0, (1.4 - emote_t) * 8.0) if emote_t > 1.0 else 1.0
	var r := Rect2(sc.x - 6, top - 18 - 3 * pop, 13, 14)
	draw_rect(r, Color("#282030"))
	draw_rect(r.grow(-1), Color.WHITE)
	draw_rect(Rect2(sc.x - 1, r.end.y - 1, 3, 3), Color("#282030"))
	draw_rect(Rect2(sc.x, r.end.y - 1, 1, 2), Color.WHITE)
	var col: Color = {"!": Color("#e83a3a"), "♥": Color("#e0407a"), "♪": Color("#3a6ad8")}.get(emote, Color("#282030"))
	BitFont.draw(self, emote, r.position + Vector2(5 if emote == "!" else 3, 3), col)

## marca de misión sobre la cabeza: "!" dorado (encargo nuevo) o "?" celeste (cumplido / entrega)
var marca := ""
func _draw_marca() -> void:
	if marca == "" or emote_t > 0.0:
		return
	var sc := _sobre_cabeza(4.0 - absf(sin(Time.get_ticks_msec() * 0.003)) * 2.0)
	var c := Vector2(sc.x, sc.y - 12)
	var oro := marca == "!"
	draw_circle(c, 7.5, Color("#2a1408"))
	draw_circle(c, 6.0, Color("#ffcc34") if oro else Color("#68ccf8"))
	draw_circle(c + Vector2(0, -1.5), 4.2, Color("#ffe478") if oro else Color("#b0eeff"))
	draw_rect(Rect2(c.x - 2, c.y + 6, 5, 2), Color("#2a1408"))
	draw_rect(Rect2(c.x - 1, c.y + 8, 3, 1), Color("#2a1408"))
	BitFont.draw(self, marca, c + Vector2(-2 if oro else -3, -4), Color.WHITE, Color("#9a5208") if oro else Color("#0e3a70"))

func _draw() -> void:
	if emote_t > 0.0:
		emote_t -= get_process_delta_time()
	if faded:
		return
	if in3d:
		_draw_emote()
		_draw_marca()
		return
	var tex := current_texture()
	var a := clampf(appear, 0.0, 1.0)
	# sombra ovalada en el suelo
	var sw := shadow_w * (1.0 - hop / 80.0) * a
	if sw > 0.5:
		var pts := PackedVector2Array()
		for k in 16:
			var ang := TAU * k / 16.0
			pts.append(Vector2(cos(ang) * sw, sin(ang) * sw * 0.42) + slide)
		draw_colored_polygon(pts, Color(0.08, 0.12, 0.1, 0.32))
	if tex == null:
		return
	material = flash_mat if flash > 0.0 else null
	if flash > 0.0:
		flash_mat.set_shader_parameter("flash", flash)
	var sc := px_scale * (a if a < 1.0 else 1.0)
	draw_set_transform(Vector2(0, -roundf(hop)) + slide.round(), 0.0, Vector2(sc, sc))
	draw_texture(tex, -anchor, Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_emote()
