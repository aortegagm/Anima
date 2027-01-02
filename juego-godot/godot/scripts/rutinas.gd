class_name Rutinas
extends RefCounted
## Rutinas de los habitantes según la hora (como js/npcai.js): riegan, barren, pescan, leen, juegan a
## pillarse, salen a correr, conversan y vuelven a casa de noche. Los datos vienen de los mapas del
## juego (gente[].js.routine). Cada tramo dice de qué hora a qué hora y qué hace:
##   stay (se queda en un lugar), patrol (recorre puntos), wander/chase (pasea o corretea en un área),
##   tasks (una lista de lugares, cada uno con su actividad y su duración) y home (entra a su casa).

var j   # jugar.gd
var m   # main.gd
var est := {}   # id -> estado de cada habitante con rutina
var zona := Rect2()   # casillas: zona de un combate en curso (nadie entra)
var gen := {}   # id -> {"sol": [...], "lluvia": [...]}: rutinas armadas por vida.gd para quien no trae una
var rng := RandomNumberGenerator.new()

const VISTA := {"up": "espalda", "down": "frente", "left": "izq", "right": "lado"}
const GLOBO := {"talk": "…", "sing": "♪", "sleep": "z", "rest": "…", "read": "…", "pray": "…", "listen": "♪"}

func _init(jugar) -> void:
	j = jugar
	m = jugar.m
	rng.randomize()

static func tiene(g: Dictionary) -> bool:
	return g.has("js") and g.js is Dictionary and g.js.has("routine") and g.js.routine is Array and not g.js.routine.is_empty()

## la rutina de alguien: la de los datos o la armada por vida.gd (con lluvia, otra)
func rutina(g: Dictionary) -> Array:
	if gen.has(g.id):
		var r: Dictionary = gen[g.id]
		if r.has("lluvia") and Reloj.es_lluvia(Reloj.clima_en(m.L)):
			return r.lluvia
		return r.sol
	return g.js.routine if tiene(g) else []

## al entrar al mapa: cada uno aparece donde le toca estar a esta hora
func armar() -> void:
	est = {}
	for g in m.L.get("gente", []):
		if not (tiene(g) or gen.has(g.id)) or g.has("entrenador"):
			continue
		var a: Actor = m.A.get(g.id)
		if a == null or not j._visible(g):
			continue
		m._stop_wander(a)
		var s := {"g": g, "a": a, "slot": null, "path": [], "wait": rng.randf_range(0.2, 1.5), "si": 0,
			"step": null, "act_t": 0.0, "gone": false, "wt": null, "pi": 0, "parado": false, "bloq": 0.0,
			"ocupado": false, "mira": 0.0}
		est[g.id] = s
		_colocar(s)

func _tramo(g: Dictionary):
	var h := Reloj.hora()
	for r in rutina(g):
		var a := float(r.get("from", 0))
		var b := float(r.get("to", 24))
		if (h >= a and h < b) if a <= b else (h >= a or h < b):
			return r
	return null

## casilla del juego original -> posición en el mapa (los pies, como en los datos de la gente)
static func pos(c) -> Vector2:
	return Vector2(float(c[0]) + 0.5, float(c[1]) + 0.7)

func _colocar(s: Dictionary) -> void:
	var r = _tramo(s.g)
	s.slot = r
	s.path = []
	s.gone = false
	s.pi = 0
	s.si = 0
	s.step = null
	if r == null:
		_mostrar(s, true)
		return
	var c = null
	if r.has("at"):
		c = r.at
	elif r.has("path"):
		c = r.path[0]
	elif r.has("steps"):
		c = r.steps[0].at
	elif r.has("area"):
		c = [int(r.area[0]) + rng.randi_range(0, int(r.area[2]) - 1), int(r.area[1]) + rng.randi_range(0, int(r.area[3]) - 1)]
	if r.get("do", "") == "home":
		s.gone = true
		_mostrar(s, false)
		if c != null:
			s.a.position = pos(c) * Main.T
		return
	_mostrar(s, true)
	if c != null and _pisable(int(c[0]), int(c[1])):
		s.a.position = pos(c) * Main.T
	if r.has("face"):
		s.a.face(VISTA.get(r.face, "frente"))

func _mostrar(s: Dictionary, si: bool) -> void:
	s.a.visible = si
	s.a.faded = not si

## ¿se puede pisar esta casilla? (casillas libres del mapa, sin obstáculos)
func en_zona(p: Vector2) -> bool:
	return zona.has_area() and zona.has_point(p)

func _pisable(x: int, y: int) -> bool:
	if y < 0 or y >= m.L.rows.size() or x < 0 or x >= String(m.L.rows[y]).length():
		return false
	if en_zona(Vector2(x + 0.5, y + 0.6)):
		return false
	var ch := String(m.L.rows[y])[x]
	if ch == "=":   # el escalón solo se baja saltando: la gente da la vuelta por el camino
		return false
	if not String(m.L.get("libres", ".:f")).contains(ch) and not m.quitados.has("%d,%d" % [x, y]):
		return false
	var c := Vector2(x + 0.5, y + 0.6)
	for o in m._obst:
		if c.x > o[1] and c.x < o[3] and c.y > o[2] and c.y < o[4]:
			return false
	return true

## camino más corto por casillas (búsqueda en anchura, como findPath del original)
func camino(desde: Vector2i, hasta: Vector2i) -> Array:
	if desde == hasta:
		return []
	var prev := {desde: desde}
	var cola: Array = [desde]
	var n := 0
	while not cola.is_empty() and n < 1500:
		n += 1
		var c: Vector2i = cola.pop_front()
		for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var q: Vector2i = c + d
			if prev.has(q):
				continue
			var meta := q == hasta
			if not meta and not _pisable(q.x, q.y):
				continue
			prev[q] = c
			if meta:
				var out: Array = []
				var k: Vector2i = q
				while k != desde:
					out.push_front(k)
					k = prev[k]
				return out
			cola.append(q)
	return []

func _destino(s: Dictionary):
	var r: Dictionary = s.slot
	match String(r.get("do", "")):
		"stay", "home":
			return r.get("at")
		"patrol":
			return r.path[s.pi % r.path.size()]
		"tasks":
			return r.steps[s.si % r.steps.size()].at
		"wander", "chase":
			if s.wt == null or Vector2i(s.wt[0], s.wt[1]) == _casilla(s.a):
				s.wt = null
				for i in 8:
					var c := [int(r.area[0]) + rng.randi_range(0, int(r.area[2]) - 1), int(r.area[1]) + rng.randi_range(0, int(r.area[3]) - 1)]
					if _pisable(c[0], c[1]):
						s.wt = c
						break
			return s.wt
	return null

static func _casilla_de(p: Vector2) -> Vector2i:
	var q := p / Main.T
	return Vector2i(int(floor(q.x)), int(floor(q.y - 0.2)))

static func _casilla(a: Actor) -> Vector2i:
	var p := a.position / Main.T
	return Vector2i(int(floor(p.x)), int(floor(p.y - 0.2)))

## lo que dice según lo que está haciendo (o de noche)
func lineas(g: Dictionary) -> Array:
	var s = est.get(g.id)
	if s:
		if s.step is Dictionary and s.step.get("say") is Array:
			return s.step.say
		if s.slot is Dictionary and s.slot.get("say") is Array:
			return s.slot.say
	if g.has("js") and g.js.get("night") is Array and not Reloj.de_dia():
		return g.js.night
	return g.get("dice", [])

## mientras hablas con alguien, se queda quieto
func parar(id: String, si: bool) -> void:
	var s = est.get(id)
	if s:
		s.parado = si
		if si:
			s.a.path = []
			s.path = []

func tick(dt: float) -> void:
	for id in est:
		var s: Dictionary = est[id]
		if not is_instance_valid(s.a):
			continue
		if s.parado and not m.ui.dlg_on:   # ya terminó la conversación
			s.parado = false
		if s.ocupado:   # vida.gd lo tiene conversando, mirando un combate o en una escena
			continue
		if s.mira > 0.0:
			s.mira -= dt
		var r = _tramo(s.g)
		if r != s.slot:
			# cambia de actividad: si estaba en casa, sale por la puerta
			if s.gone:
				if (j.P.position - s.a.position).length() < Main.T.x * 0.8:
					continue
				s.gone = false
				_mostrar(s, true)
				if _cerca(s):
					m.sfx("puerta", -14.0)
			s.slot = r
			s.path = []
			s.pi = 0
			s.si = 0
			s.wt = null
			s.wait = 0.0
			s.step = null
		if r == null or s.gone or s.parado:
			continue
		s.act_t += dt
		_actividad(s, dt)
		if s.a.path.size() > 0:   # caminando hacia la siguiente casilla
			continue
		if s.wait > 0.0:
			s.wait -= dt
			continue
		var t0 = _destino(s)
		if not (t0 is Array):
			continue
		var t: Array = t0
		var aqui := _casilla(s.a)
		var meta := Vector2i(int(t[0]), int(t[1]))
		if aqui == meta:
			s.path = []
			_llego(s, r)
			continue
		if s.path.is_empty():
			s.path = camino(aqui, meta)
			if s.path.is_empty():
				s.wait = 1.0
				s.wt = null
				continue
		var sig: Vector2i = s.path[0]
		var p := pos([sig.x, sig.y])
		if String(r.get("do", "")) == "home" and sig == meta:
			p = Vector2(meta.x + 0.5, meta.y + 0.9)   # hasta la puerta
		if en_zona(p):   # hay un combate ahí: espera y mira
			s.wait = 1.5
			s.path = []
			s.a.face_to((zona.position + zona.size / 2.0) * Main.T)
			continue
		# no atraviesa al jugador ni a tu ánima: espera un poco
		if (j.P.position / Main.T - p).length() < 0.7 or (j.comp and j.comp.visible and (j.comp.position / Main.T - p).length() < 0.6):
			s.wait = 0.6
			s.path = []
			s.a.face_to(p * Main.T)
			continue
		s.path.pop_front()
		s.a.hop = 0.0
		s.a.path = [p * Main.T]
		s.a.speed = 34.0 * float(r.get("speed", 1.0))
		s.a.run_action = "caminar"

func _cerca(s: Dictionary) -> bool:
	var d: Vector2 = (s.a.position - j.P.position) / Main.T
	return absf(d.x) < 11 and absf(d.y) < 9

func _llego(s: Dictionary, r: Dictionary) -> void:
	match String(r.get("do", "")):
		"home":
			s.gone = true
			_mostrar(s, false)
			if _cerca(s):
				m.sfx("puerta", -14.0)
		"patrol":
			s.pi = (s.pi + 1) % r.path.size()
			s.wait = float(r.pause) if r.has("pause") else rng.randf_range(0.5, 2.0)
		"wander":
			s.wait = rng.randf_range(1.0, 3.5)
			s.wt = null
			if rng.randf() < 0.4:
				s.a.face(["frente", "espalda", "izq", "lado"][rng.randi() % 4])
		"chase":
			s.wait = rng.randf_range(0.0, 0.3)
			s.wt = null
		"tasks":
			var st: Dictionary = r.steps[s.si % r.steps.size()]
			if s.step != st:
				s.step = st
				s.act_t = 0.0
				if st.has("face"):
					s.a.face(VISTA.get(st.face, "frente"))
				s.wait = float(st.dur) if st.get("dur") != null else rng.randf_range(3.0, 6.0)
				return
			s.si = (s.si + 1) % r.steps.size()
			s.step = null
		_:
			if r.has("face"):
				s.a.face(VISTA.get(r.face, "frente"))

## lo que se ve mientras hace algo: gotas al regar, polvo al barrer o cavar, globitos al conversar
func _actividad(s: Dictionary, dt: float) -> void:
	if s.a.path.size() > 0 or s.mira > 0.0:   # caminando, o mirándote porque pasaste cerca
		return
	var st = s.step if s.step is Dictionary else s.slot
	if not (st is Dictionary) or st.get("act") == null:
		return
	var act := String(st.act)
	var t: float = s.act_t
	var a: Actor = s.a
	var frente := {"lado": Vector2(1, 0), "izq": Vector2(-1, 0), "frente": Vector2(0, 1), "espalda": Vector2(0, -1)}.get(a.view, Vector2(0, 1)) as Vector2
	var mano := a.position + frente * Vector2(14, 6) + Vector2(0, -16)
	match act:
		"water":
			if rng.randf() < dt * 14.0:
				m.fx.p_add(mano + Vector2(rng.randf_range(-3, 3), 0), Vector2(frente.x * 12 + rng.randf_range(-6, 6), rng.randf_range(-10, 4)), 0.5, Color("#8cd0ff"), 1.5, 160, "")
		"sweep":
			a.view = "izq" if int(t * 3.0) % 2 == 0 else "lado"
			if rng.randf() < dt * 6.0:
				m.fx.p_add(a.position + Vector2(rng.randf_range(-10, 10), -2), Vector2(rng.randf_range(-14, 14), rng.randf_range(-12, -4)), 0.6, Color(0.85, 0.78, 0.66, 0.7), 2.0, 20, "")
		"dig", "work":
			if int(t * 2.5) % 2 == 0 and rng.randf() < dt * 8.0:
				m.fx.p_add(mano + Vector2(0, 14), Vector2(rng.randf_range(-16, 16), rng.randf_range(-30, -12)), 0.5, Color("#8a6a40"), 1.5, 140, "")
		"look":
			a.view = ["izq", "espalda", "lado"][int(t * 0.7) % 3]
		"stretch":
			a.view = "espalda" if int(t * 1.5) % 2 == 0 else "frente"
		"fish":
			if rng.randf() < dt * 0.4:
				m.fx.p_add(a.position + frente * 40 + Vector2(0, -2), Vector2(0, -8), 0.6, Color(0.8, 0.95, 1.0, 0.8), 2.0, 0, "")
		"play", "exercise":   # saltitos (niños jugando, alguien haciendo ejercicio)
			var k := fmod(t * (2.2 if act == "play" else 1.4), 1.0)
			a.hop = absf(sin(k * PI)) * (5.0 if act == "play" else 3.0) if k < 0.5 else 0.0
			if act == "exercise" and int(t * 0.7) % 2 == 1:
				a.view = "frente"
			elif act == "play" and rng.randf() < dt * 0.3:
				a.view = ["frente", "izq", "lado"][rng.randi() % 3]
		"hammer":   # martilla: chispas naranjas y un golpe seco si estás cerca
			var k2 := fmod(t, 0.9)
			if k2 < dt * 1.01:
				for i in 5:
					m.fx.p_add(mano + Vector2(0, 10), Vector2(rng.randf_range(-30, 30), rng.randf_range(-44, -14)), 0.4, Color("#ffb050") if i % 2 == 0 else Color("#fff0a0"), 1.5, 160, "")
				if _cerca(s) and (a.position - j.P.position).length() < Main.T.x * 6.0:
					m.sfx("golpe", -24.0)
		"paint":   # pinta: gotitas de colores
			if rng.randf() < dt * 3.0:
				var pc: Color = [Color("#e85a5a"), Color("#5aa0e8"), Color("#f0d050"), Color("#6ac060")][rng.randi() % 4]
				m.fx.p_add(mano, Vector2(frente.x * 10 + rng.randf_range(-4, 4), rng.randf_range(-6, 6)), 0.6, pc, 1.5, 60, "")
		"cook":   # cocina: vapor que sube
			if rng.randf() < dt * 4.0:
				m.fx.p_add(mano + Vector2(rng.randf_range(-4, 4), 0), Vector2(rng.randf_range(-3, 3), rng.randf_range(-18, -10)), 1.2, Color(1, 1, 1, 0.45), 2.5, -4, "")
		"smell":   # huele las flores
			a.view = "frente" if int(t * 0.5) % 3 == 0 else a.view
			if fmod(t, 4.0) < dt * 1.01:
				a.show_emote("♥", 1.4)
		"search":   # busca algo en el pasto
			a.view = ["izq", "frente", "lado", "frente"][int(t * 0.8) % 4]
			if fmod(t, 5.0) < dt * 1.01:
				a.show_emote("?", 1.3)
		"clap":   # aplaude
			var k3 := fmod(t * 3.0, 1.0)
			a.hop = 1.5 if k3 < 0.3 else 0.0
			if fmod(t, 3.0) < dt * 1.01:
				a.show_emote("♥", 1.2)
		_:
			if GLOBO.has(act) and fmod(t, 2.6) < dt * 1.01:
				a.show_emote(GLOBO[act], 1.6)
