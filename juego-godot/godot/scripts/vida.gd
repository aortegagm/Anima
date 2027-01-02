class_name Vida
extends RefCounted
## Mundo vivo (pedido de Alejandro: «que no estén simplemente ahí parados, que estén haciendo algo»).
## Se arma al entrar a cada mapa y corre solo mientras caminas por el mundo:
##  - Rutinas para todos: a quien no trae una en los datos se le arma según su oficio (el granjero
##    riega, el herrero martilla, los niños juegan, la abuela lee), distinta cada día, con la hora
##    (de noche entran a sus casas) y con el clima (si llueve, la mayoría corre a refugiarse).
##  - Te miran y te saludan cuando pasas (según la hora, el clima, tu ánima y tus medallas).
##  - Entrenadores activos: entrenan a su ánima con ataques de verdad, buscan en la hierba o
##    descansan; al verte dejan lo que hacían y vienen («!»). Los vencidos siguen con lo suyo.
##  - Conversan entre ellos con globos de texto; los temas siguen tu avance.
##  - Combates de práctica entre entrenadores, con curiosos mirando; si estabas mirando, el
##    ganador te desafía.
##  - Ánimas mascota que pasean con sus dueños.
##  - Gente que sale de una casa y entra a otra; viajeros que cruzan las rutas.
##  - Escenas al azar: un ánima que se escapa (atrápala y el niño te lo agradece), un músico en
##    la plaza con público, un pescador que saca algo (o una bota).
## Los personajes de la historia, las tiendas y los guardias no se mueven de su lugar (podrían
## bloquear o desbloquear caminos): solo miran, saludan y reaccionan.

var j   # jugar.gd
var m   # main.gd
var R: Rutinas
var rng := RandomNumberGenerator.new()
var rapido := 1.0          # VIDA_RAPIDO=3 en las pruebas: todo pasa más seguido
var exterior := false
var pueblo := false        # ciudad o pueblo (no ruta, no cueva)
var libres: Array = []     # ids: se mueven, conversan, miran combates
var fijos: Array = []      # ids: no se mueven de su lugar
var entren := {}           # id -> cerebro del entrenador
var mascotas := {}         # id del dueño -> {a, k}
var saludo_cd := {}        # id -> segundos hasta que vuelva a saludarte
var vuelve_vista := {}     # id -> [segundos, vista]: los fijos vuelven a mirar donde miraban
var conv: Array = []       # conversaciones en curso
var conv_t := 4.0
var conv_cd := {}          # id -> segundos hasta que vuelva a conversar (que no sean siempre los mismos)
var duelo := {}            # combate de práctica en curso
var duelo_t := 20.0
var escena := {}           # escena al azar en curso
var escena_t := 25.0
var pasan: Array = []      # gente de paso (no está en los datos del mapa)
var pasan_t := 6.0
var puertas: Array = []    # Vector2i de las puertas del mapa
var bordes: Array = []     # Vector2i: casillas pisables en los bordes con salida
var prohibidas := {}       # Vector2i -> true: nadie se queda parado ahí (salidas, disparadores)
var pausado := false
var en_combate := false    # hay un combate en el mapa: nadie entra a la zona, algunos miran
var publico: Array = []    # {a, path, s|b, llego, t}: los que se acercaron a mirar el combate
var _pelea_c := Vector2.ZERO
var _clima := ""
var _pool: Array = []      # actores de ánimas y de gente de paso que se reutilizan
var _blanco: Actor = null  # blanco invisible para los ataques de entrenamiento
var _n := 0

const OFICIO := {"farmer": "granjero", "oldman": "mayor", "oldwoman": "mayor", "abuela": "mayor",
	"kid2": "nino", "boy": "nino", "youngster": "nino", "nino": "nino", "girl": "joven", "lass": "joven",
	"chica": "joven", "jogger": "deportista", "worker": "obrero", "smith": "herrero", "fisher": "pescador",
	"sailor": "pescador", "swimmer": "pescador", "baker": "panadero", "artist": "artista", "mailman": "cartero",
	"monk": "monje", "hiker": "excursionista", "scientist": "cientifico", "bug": "cazabichos", "mom": "casa",
	"sister": "casa", "guide": "vecino", "tomas": "nino"}
## actividades de cada oficio: [actividad, dónde (agua, flores, camino, pasto, cualquiera), segundos]
const ACTS := {
	"granjero": [["water", "flores", 9], ["dig", "pasto", 8], ["look", "cualquiera", 5], ["stretch", "cualquiera", 4], ["water", "pasto", 7]],
	"mayor": [["read", "cualquiera", 10], ["look", "agua", 8], ["rest", "cualquiera", 9], ["smell", "flores", 6], ["talk", "camino", 6]],
	"nino": [["play", "pasto", 7], ["play", "camino", 6], ["look", "agua", 5], ["search", "pasto", 6], ["sing", "cualquiera", 4]],
	"joven": [["smell", "flores", 6], ["look", "agua", 6], ["sing", "cualquiera", 6], ["water", "flores", 6], ["read", "cualquiera", 7]],
	"deportista": [["exercise", "camino", 7], ["stretch", "cualquiera", 5], ["exercise", "pasto", 6]],
	"obrero": [["dig", "pasto", 8], ["hammer", "cualquiera", 8], ["work", "cualquiera", 7], ["rest", "cualquiera", 5]],
	"herrero": [["hammer", "cualquiera", 10], ["look", "cualquiera", 4], ["hammer", "cualquiera", 8]],
	"pescador": [["fish", "agua", 14], ["look", "agua", 6], ["rest", "cualquiera", 6], ["fish", "agua", 12]],
	"panadero": [["cook", "cualquiera", 9], ["sweep", "camino", 7], ["talk", "camino", 5]],
	"artista": [["paint", "cualquiera", 12], ["look", "flores", 6], ["sing", "cualquiera", 6]],
	"cartero": [["look", "camino", 3], ["talk", "camino", 4]],
	"monje": [["pray", "cualquiera", 12], ["look", "agua", 6], ["rest", "cualquiera", 7]],
	"excursionista": [["look", "cualquiera", 6], ["stretch", "cualquiera", 4], ["search", "pasto", 6], ["rest", "cualquiera", 5]],
	"cientifico": [["search", "pasto", 7], ["read", "cualquiera", 8], ["look", "flores", 6]],
	"cazabichos": [["search", "pasto", 8], ["search", "flores", 7], ["look", "cualquiera", 4]],
	"casa": [["cook", "cualquiera", 10], ["sweep", "cualquiera", 8], ["read", "cualquiera", 7], ["look", "cualquiera", 5]],
	"vecino": [["look", "cualquiera", 6], ["talk", "camino", 5], ["smell", "flores", 5], ["sweep", "camino", 6], ["read", "cualquiera", 6]],
}
const FIJO_LOOK := ["nurse", "clerk", "guard", "prof", "rival", "vesper", "grunt", "nyx"]
const MASCOTA_LOOK := ["kid2", "boy", "youngster", "girl", "lass", "oldwoman", "hiker", "nino", "chica", "oldman", "sister"]
const PASO_LOOK := ["lass", "boy", "oldwoman", "worker", "baker", "girl", "oldman", "hiker", "youngster", "sailor"]
const PASO_NOMBRE := ["Vecina", "Vecino", "Señora", "Señor", "Joven", "Viajera", "Viajero"]
const SALVAJES := ["rabin", "pipio", "larvita", "hongui", "semillin", "voltin", "brisin", "guijin", "umbrin", "psiqui", "escamin"]
const LIDERES := ["Hiedra", "Bruna", "Nerón", "Ascua", "Brisa", "Selene"]
const VISTA := {"up": "espalda", "down": "frente", "left": "izq", "right": "lado"}
const DIR := {"lado": Vector2i(1, 0), "izq": Vector2i(-1, 0), "frente": Vector2i(0, 1), "espalda": Vector2i(0, -1)}
const CERCA := ["zarpazo", "carga", "colmillo", "acometida", "garra_umbria"]

var _bot := OS.get_environment("BOT") != ""
func _log(t: String) -> void:
	if _bot:
		print("vida: %s  [%s]" % [t, Reloj.texto()])

func _init(jugar) -> void:
	j = jugar
	m = jugar.m
	rng.randomize()
	if OS.get_environment("VIDA_DUELO") != "":   # pruebas: el combate de práctica empieza al tiro
		duelo_t = 1.0
	if OS.get_environment("VIDA_ESCENA") != "":
		escena_t = 7.0
	var rv := OS.get_environment("VIDA_RAPIDO")
	if rv != "":
		rapido = maxf(1.0, float(rv))

# ================================================================ armar
## se llama al entrar al mapa, antes de que las rutinas coloquen a cada uno
func preparar(rut: Rutinas) -> void:
	R = rut
	var L: Dictionary = m.L
	exterior = not (L.get("interior", false) or L.get("cueva", false) or L.get("grieta", false))
	pueblo = exterior and int(L.get("w", 0)) > 0 and not String(L.get("id", "")).begins_with("ruta") and not ["bosque", "arena_practica"].has(String(L.get("id", "")))
	m.ui.proyectar = _proyectar
	m.ui.callar()
	# puertas, bordes con salida y casillas donde nadie debe quedarse parado
	for s in L.get("salidas", []):
		if s.has("tile"):
			var t := Vector2i(int(s.tile[0]), int(s.tile[1]))
			if s.get("puerta", false):
				puertas.append(t)
			for dx in range(-1, 2):
				for dy in range(-1, 3):
					prohibidas[t + Vector2i(dx, dy)] = true
		elif s.has("borde"):
			_bordes(String(s.borde))
	for d in L.get("disparadores", []):
		if d.has("x") and d.has("y"):
			prohibidas[Vector2i(int(floor(float(d.x))), int(floor(float(d.y))))] = true
	# quién es quién
	for g in L.get("gente", []):
		var a: Actor = m.A.get(g.id)
		if a == null or not j._visible(g) or g.has("criatura"):
			continue
		if g.has("entrenador"):
			_cerebro(g, a)
			continue
		var js: Dictionary = g.get("js", {}) if g.get("js") is Dictionary else {}
		if g.has("guion") or g.has("oculto_si") or g.has("muestra_si") or js.has("shop") or String(g.look) in FIJO_LOOK:
			fijos.append(g.id)
			continue
		if g.has("ruta"):   # ya pasean por su camino (m._wander): solo saludan
			fijos.append(g.id)
			continue
		if not Rutinas.tiene(g):
			var r := _generar(g)
			if r.is_empty():
				fijos.append(g.id)
				continue
			R.gen[g.id] = r
		elif exterior and pueblo and hash(String(g.id)) % 10 < 8:
			# los que traen rutina de los datos: con lluvia, a su casa (la de su rutina o la puerta más cercana)
			var casa = null
			for t in g.js.routine:
				if String(t.get("do", "")) == "home" and t.has("at"):
					casa = t.at
			if casa == null:
				var pos0 := Vector2(float(g.x), float(g.y))
				var md := 16.0
				for p in puertas:
					if (Vector2(p) - pos0).length() < md:
						md = (Vector2(p) - pos0).length()
						casa = [p.x, p.y]
			if casa != null:
				R.gen[g.id] = {"sol": g.js.routine, "lluvia": [{"from": 0.0, "to": 24.0, "do": "home", "at": casa}]}
		libres.append(g.id)
	_clima = Reloj.clima_en(L)
	_log("mapa %s: %d libres, %d fijos, %d entrenadores, %d puertas, %d bordes" % [L.get("id", ""), libres.size(), fijos.size(), entren.size(), puertas.size(), bordes.size()])

## después de colocar a todos: mascotas y blanco de entrenamiento
func armar() -> void:
	if exterior or String(m.L.get("id", "")).begins_with("casa"):
		_mascotas()

func _bordes(lado: String) -> void:
	var L: Dictionary = m.L
	var w := int(L.w)
	var h := int(L.h)
	for i in (w if lado in ["n", "s"] else h):
		var t: Vector2i
		match lado:
			"n": t = Vector2i(i, 0)
			"s": t = Vector2i(i, h - 1)
			"w": t = Vector2i(0, i)
			_: t = Vector2i(w - 1, i)
		if R._pisable(t.x, t.y):
			bordes.append(t)

# ================================================================ rutinas generadas
## casillas alcanzables desde donde está, hasta 'rad' pasos, sin las prohibidas
func _alrededor(desde: Vector2i, rad: int) -> Array:
	var vis := {desde: 0}
	var cola: Array = [desde]
	var out: Array = []
	while not cola.is_empty():
		var c: Vector2i = cola.pop_front()
		var d: int = vis[c]
		if d > 0 and not prohibidas.has(c):
			out.append(c)
		if d >= rad:
			continue
		for v in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var q: Vector2i = c + v
			if vis.has(q) or not R._pisable(q.x, q.y):
				continue
			vis[q] = d + 1
			cola.append(q)
	return out

func _ch(t: Vector2i) -> String:
	var rows: Array = m.L.rows
	if t.y < 0 or t.y >= rows.size() or t.x < 0 or t.x >= String(rows[t.y]).length():
		return ""
	return String(rows[t.y])[t.x]

## de qué tipo es una casilla (para elegir dónde hacer cada cosa) y hacia dónde mirar
func _clase(t: Vector2i) -> Array:
	for v in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
		var c := _ch(t + v)
		if c in ["~", "w", "W", "≈"]:
			return ["agua", _cara(v)]
	for v in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
		if _ch(t + v) == "f" or _ch(t) == "f":
			return ["flores", _cara(v)]
	var c0 := _ch(t)
	if c0 == ":" or c0 == "_" or c0 == "t":
		return ["camino", ""]
	return ["pasto", ""]

static func _cara(v: Vector2i) -> String:
	return {Vector2i(0, 1): "down", Vector2i(1, 0): "right", Vector2i(-1, 0): "left", Vector2i(0, -1): "up"}.get(v, "down")

## vecinos pisables (para no pararse en pasillos de una casilla)
func _holgura(t: Vector2i) -> int:
	var n := 0
	for v in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		if R._pisable(t.x + v.x, t.y + v.y):
			n += 1
	return n

## arma la rutina de alguien según su oficio: mañana, mediodía, tarde, atardecer y noche, distinta cada día
func _generar(g: Dictionary) -> Dictionary:
	var casa := Vector2i(int(floor(float(g.x))), int(floor(float(g.y) - 0.7)))
	var interior: bool = not exterior
	var zona := _alrededor(casa, 3 if interior else 7)
	var buenas: Array = []
	for t in zona:
		if _holgura(t) >= 5:
			buenas.append(t)
	if buenas.size() < 3:
		return {}
	var oficio: String = OFICIO.get(String(g.look), "vecino")
	var acts: Array = ACTS[oficio]
	var por := {"agua": [], "flores": [], "camino": [], "pasto": [], "cualquiera": buenas}
	var cara := {}
	for t in buenas:
		var cl := _clase(t)
		por[cl[0]].append(t)
		cara[t] = cl[1]
	var r := RandomNumberGenerator.new()
	r.seed = hash(String(g.id)) + Reloj.dia * 7919
	var puerta = null   # la puerta más cercana (de noche y con lluvia entra ahí)
	if exterior and pueblo:
		var mejor := 99.0
		for p in puertas:
			var d: float = Vector2(p - casa).length()
			if d < mejor and d < 16.0:
				mejor = d
				puerta = p
	var plan := func(n: int) -> Dictionary:
		var steps: Array = []
		for i in n:
			var ac: Array = acts[r.randi() % acts.size()]
			var donde: String = String(ac[1])
			var lista: Array = por.get(donde, [])
			if lista.is_empty():
				lista = buenas
			var t: Vector2i = lista[r.randi() % lista.size()]
			var st := {"at": [t.x, t.y], "act": ac[0], "dur": float(ac[2]) * r.randf_range(0.8, 1.4)}
			var cr: String = cara.get(t, "")
			st["face"] = cr if cr != "" else ["down", "left", "right", "up"][r.randi() % 4]
			steps.append(st)
		return {"do": "tasks", "steps": steps}
	var sol: Array = []
	var add := func(a: float, b: float, d: Dictionary) -> void:
		d["from"] = a
		d["to"] = b
		sol.append(d)
	if oficio == "nino" and exterior:
		# los niños corretean por la mañana y la tarde; al mediodía juegan tranquilos
		var x0 := casa.x - 3
		var y0 := casa.y - 2
		add.call(7.0, 11.0, {"do": "chase", "area": [x0, y0, 7, 5], "speed": 1.5} if r.randf() < 0.6 else plan.call(3))
		add.call(11.0, 14.0, plan.call(3))
		add.call(14.0, 19.5, {"do": "chase", "area": [x0, y0, 7, 5], "speed": 1.4} if r.randf() < 0.5 else plan.call(4))
	elif oficio == "deportista" and exterior:
		var ruta: Array = []
		for i in 4:
			var t: Vector2i = buenas[r.randi() % buenas.size()]
			ruta.append([t.x, t.y])
		add.call(6.0, 10.0, {"do": "patrol", "path": ruta, "speed": 1.7, "pause": 0.5})
		add.call(10.0, 16.0, plan.call(3))
		add.call(16.0, 19.5, {"do": "patrol", "path": ruta, "speed": 1.6, "pause": 0.4})
	elif oficio == "cartero" and exterior and puertas.size() >= 2:
		var ruta2: Array = []
		for p in puertas:
			ruta2.append([p.x, p.y + 1])
		add.call(7.0, 17.0, {"do": "patrol", "path": ruta2, "speed": 1.3, "pause": 1.5})
		add.call(17.0, 20.0, plan.call(2))
	else:
		add.call(6.0, 9.0, plan.call(2))
		add.call(9.0, 12.5, plan.call(3 + r.randi() % 2))
		if puerta != null and r.randf() < 0.5:   # almuerzo en casa
			add.call(12.5, 13.5, {"do": "home", "at": [puerta.x, puerta.y]})
		else:
			add.call(12.5, 13.5, plan.call(2))
		if r.randf() < 0.35 and not interior:
			var x1 := casa.x - 2
			var y1 := casa.y - 2
			add.call(13.5, 17.0, {"do": "wander", "area": [x1, y1, 5, 4]})
		else:
			add.call(13.5, 17.0, plan.call(3 + r.randi() % 2))
		add.call(17.0, 20.5, plan.call(2))
	# noche: a casa; algunos trasnochan un rato
	var trasnocha := r.randf() < 0.25
	var fin_dia := 22.5 if trasnocha else 20.5
	if sol.back().get("to", 20.5) < fin_dia:
		add.call(float(sol.back().to), fin_dia, plan.call(2))
	if puerta != null:
		add.call(fin_dia, 6.0, {"do": "home", "at": [puerta.x, puerta.y]})
	else:
		var t0: Vector2i = buenas[0] if interior else casa
		if not R._pisable(t0.x, t0.y):
			t0 = buenas[0]
		add.call(fin_dia, 6.0, {"do": "stay", "at": [t0.x, t0.y], "act": "sleep" if interior else "rest", "face": "down"})
	var out := {"sol": sol}
	# con lluvia: casi todos a casa (el pescador y los niños a veces se quedan)
	if puerta != null and (r.randf() < 0.8 or not oficio in ["pescador", "nino"]):
		out["lluvia"] = [{"from": 0.0, "to": 24.0, "do": "home", "at": [puerta.x, puerta.y]}]
	return out

# ================================================================ cada cuadro
func tick(dt: float) -> void:
	if pausado or R == null:
		return
	dt *= rapido
	if en_combate:   # el mundo sigue, pero nada que interrumpa: sin saludos, charlas ni escenas nuevas
		for id in entren:
			_pensar_entrenador(entren[id], dt)
		_tick_mascotas(dt)
		_tick_pasan(dt)
		_tick_publico(dt)
		_despejar_zona()
		return
	_clima_cambia()
	_saludos(dt)
	for id in entren:
		_pensar_entrenador(entren[id], dt)
	_tick_mascotas(dt)
	_tick_conv(dt)
	_tick_duelo(dt)
	_tick_pasan(dt)
	_tick_escena(dt)

# ================================================================ combate en el mapa
## empieza un combate ahí mismo (jugar.combate): la zona queda cerrada (R.zona), se cortan los
## combates de práctica, charlas y escenas, los entrenadores guardan su ánima y unos pocos curiosos
## se acercan al borde a mirar
func combate_inicio(c: Vector2, rx: float, ry: float, rival: Actor) -> void:
	if R == null:
		return
	en_combate = true
	_pelea_c = c
	R.zona = Rect2(c - Vector2(rx, ry), Vector2(rx, ry) * 2.0)
	m.zona_combate = R.zona
	m.ui.callar()
	_fin_duelo(false)
	for cv in conv.duplicate():
		_fin_conv(cv)
	_fin_escena()
	for id in entren:
		var b: Dictionary = entren[id]
		if not is_instance_valid(b.a):
			continue
		_guardar_pet(b, false)
		b.path = []
		if b.a == rival:
			b.st = "duelo"   # lo mueve el combate
		elif not b.lider:
			b.st = "vigila"
			b.t = 999.0
	publico.clear()
	# curiosos: hasta 3 cerca (menos en rutas), que no estén ocupados
	var cand: Array = []
	for id in libres:
		if _disponible(id) and (R.est[id].a.position / Main.T - c).length() < 13.0:
			cand.append({"a": R.est[id].a, "s": R.est[id]})
	for id in entren:
		var b: Dictionary = entren[id]
		if is_instance_valid(b.a) and b.a != rival and not b.lider and b.a.visible and not b.a.faded and (b.a.position / Main.T - c).length() < 13.0:
			cand.append({"a": b.a, "b": b})
	cand.shuffle()
	var puestos := _puestos_borde()
	var maxp := 3 if _grande() else 2
	for w in cand:
		if publico.size() >= maxp or puestos.is_empty():
			break
		var a: Actor = w.a
		var aqui := Rutinas._casilla(a)
		var mejor := -1
		var md := 99.0
		for i in puestos.size():
			var dd := (Vector2(puestos[i]) - Vector2(aqui)).length()
			if dd < md:
				md = dd
				mejor = i
		if mejor < 0 or md > 10.0:
			continue
		var meta: Vector2i = puestos[mejor]
		puestos.remove_at(mejor)
		w["path"] = R.camino(aqui, meta)
		if w.path.is_empty() and aqui != meta:
			continue
		w["llego"] = false
		w["t"] = rng.randf_range(2.0, 4.0)
		w["vel"] = 48.0
		if w.has("s"):
			w.s.ocupado = true
			w.s.path = []
		else:
			w.b.st = "mira"
		a.show_emote("!", 1.0)
		publico.append(w)
	_log("combate en el mapa: %d miran" % publico.size())

## casillas justo fuera del borde de la zona, de donde se ve bien
func _puestos_borde() -> Array:
	var z: Rect2 = R.zona
	var out: Array = []
	for y in range(int(floor(z.position.y)) - 2, int(ceil(z.end.y)) + 2):
		for x in range(int(floor(z.position.x)) - 2, int(ceil(z.end.x)) + 2):
			var c := Vector2(x + 0.5, y + 0.6)
			if z.has_point(c) or not z.grow(1.6).has_point(c):
				continue
			var t := Vector2i(x, y)
			if R._pisable(x, y) and not prohibidas.has(t) and t != Rutinas._casilla(j.P):
				out.append(t)
	out.shuffle()
	return out

func _tick_publico(dt: float) -> void:
	for w in publico:
		var a: Actor = w.a
		if not is_instance_valid(a):
			continue
		if not w.llego:
			if _andar(w, dt):
				w.llego = true
			continue
		if not a.path.is_empty():
			continue
		a.face_to(j.comp.position.lerp(j._rival_actor.position, 0.5) if j.comp and j._rival_actor and is_instance_valid(j._rival_actor) else _pelea_c * Main.T)
		w.t = float(w.t) - dt
		if float(w.t) <= 0.0:
			w.t = rng.randf_range(3.0, 6.0)
			var r := rng.randf()
			if r < 0.35:
				a.show_emote(["!", "♪", "♥"][rng.randi() % 3], 1.1)
			elif r < 0.55:
				a.hop = 3.0
				m.get_tree().create_timer(0.16).timeout.connect(func(): if is_instance_valid(a): a.hop = 0.0)
			elif r < 0.68:
				_decir(a, ["¡Vamos!", "¡Uy, qué golpe!", "¡Esquiva!", "¡Dale!", "¡Bien!"][rng.randi() % 5], 1.6)

## terminó el combate: la zona se abre y cada uno vuelve a lo suyo
func combate_fin() -> void:
	if R == null:
		return
	en_combate = false
	R.zona = Rect2()
	m.zona_combate = Rect2()
	for w in publico:
		if w.has("s"):
			w.s.ocupado = false
			w.s.mira = 2.0
			w.s.path = []
		elif w.has("b"):
			w.b.st = "volver"
			w.b.path = []
		if is_instance_valid(w.a) and rng.randf() < 0.5:
			w.a.show_emote("♥" if rng.randf() < 0.6 else "!", 1.2)
	publico.clear()
	for id in entren:
		var b: Dictionary = entren[id]
		if is_instance_valid(b.a) and not b.lider and b.st != "volver":
			b.st = "vigila"
			b.t = rng.randf_range(6.0, 12.0)
			b.a.hop = 0.0

## pausa: durante un combate o una escena de la historia se esconden las ánimas de la gente y se
## cortan las conversaciones
func pausa() -> void:
	pausado = true
	m.ui.callar()
	_fin_duelo(false)
	for c in conv.duplicate():
		_fin_conv(c)
	_fin_escena()
	for id in mascotas:
		var ms: Dictionary = mascotas[id]
		ms.a.visible = false
	for id in entren:
		var b: Dictionary = entren[id]
		_guardar_pet(b, false)
		b.st = "volver"
		b.path = []

func reanudar() -> void:
	pausado = false
	for id in entren:
		var b: Dictionary = entren[id]
		if is_instance_valid(b.a):
			b.st = "vigila"
			b.t = rng.randf_range(4.0, 9.0)
			b.a.hop = 0.0

# ================================================================ utilidades
func _proyectar(a: Actor) -> Vector2:
	var cam: Camera3D = m.mundo.cam3
	var p3: Vector3 = m.mundo.to3(a.position, a.anchor.y * a.px_scale * 0.92 + a.hop)
	if cam.is_position_behind(p3):
		return Vector2.INF
	return cam.unproject_position(p3) / 4.0

func _lejos(a: Actor) -> float:
	return (a.position - j.P.position).length() / Main.T.x

func _en_vista(a: Actor) -> bool:   # cerca de la cámara (vale la pena mostrar efectos)
	var d: Vector2 = (a.position - j.P.position) / Main.T
	return absf(d.x) < 12.0 and absf(d.y) < 9.0

func _est(id: String):
	return R.est.get(id)

func _disponible(id: String) -> bool:
	var s = R.est.get(id)
	if s == null or not is_instance_valid(s.a):
		return false
	return not s.gone and not s.ocupado and not s.parado and s.a.visible and s.a.path.is_empty()

func _decir(a: Actor, txt: String, dur := 2.8) -> void:
	if a and is_instance_valid(a) and a.visible and _lejos(a) < 13.0:
		m.ui.charla(a, _rellenar(txt), dur)

## el nombre de alguien; muchos vecinos no tienen uno en los datos
static func _nom(g: Dictionary) -> String:
	var n := String(g.get("nombre", "")).strip_edges()
	if n != "":
		return n
	var lk := String(g.get("look", ""))
	if lk in ["boy", "kid2", "youngster", "nino", "tomas"]:
		return "Niño"
	if lk in ["girl", "chica", "sister"]:
		return "Niña"
	if lk in ["oldman"]:
		return "Abuelo"
	if lk in ["oldwoman", "abuela"]:
		return "Abuela"
	if lk in ["lass", "swimmer", "nurse", "mom", "artist"]:
		return "Vecina"
	return "Vecino"

func _nombre_anima(k: String) -> String:
	return String(j.ANIMA.get(k, [k])[0])

func _salvaje_del_lugar() -> String:
	var lista: Array = []
	for s in m.L.get("salvajes", []):
		if s is Array and not s.is_empty():
			lista.append(String(s[0]))
	if lista.is_empty():
		lista = SALVAJES
	return lista[rng.randi() % lista.size()]

func _ultimo_lider() -> String:
	var n := ""
	for i in 6:
		if j.flags.get("badge%d" % (i + 1), false):
			n = LIDERES[i]
	return n

func _rellenar(t: String) -> String:
	if t.contains("{pueblo}"):
		t = t.replace("{pueblo}", String(m.L.get("nombre", "aquí")))
	if t.contains("{anima}"):
		t = t.replace("{anima}", _nombre_anima(_salvaje_del_lugar()))
	if t.contains("{compa}"):
		t = t.replace("{compa}", _nombre_anima(j.comp.key) if j.comp else "ánima")
	if t.contains("{lider}"):
		var l := _ultimo_lider()
		t = t.replace("{lider}", l if l != "" else "la líder")
	return t

## camina paso a paso por una lista de casillas; devuelve true al llegar. No atraviesa al jugador.
func _andar(w: Dictionary, dt: float) -> bool:
	var a: Actor = w.a
	if a.path.size() > 0:
		return false
	var path: Array = w.path
	if path.is_empty():
		return true
	var sig: Vector2i = path[0]
	var p := Rutinas.pos([sig.x, sig.y])
	if R.en_zona(p) or (j.P.position / Main.T - p).length() < 0.75 or (j.comp and j.comp.visible and (j.comp.position / Main.T - p).length() < 0.6):
		w["bloq"] = float(w.get("bloq", 0.0)) + dt
		a.face_to(p * Main.T)
		if float(w.bloq) > 3.0:   # no le abres paso: se rinde
			path.clear()
			return true
		return false
	w["bloq"] = 0.0
	path.pop_front()
	a.hop = 0.0
	a.path = [p * Main.T]
	a.speed = float(w.get("vel", 34.0))
	a.run_action = "caminar"
	return false

func _ir(w: Dictionary, meta: Vector2i) -> bool:
	w["path"] = R.camino(Rutinas._casilla(w.a), meta)
	return not w.path.is_empty() or Rutinas._casilla(w.a) == meta

func _actor_anima(k: String, p: Vector2, v: String) -> Actor:
	for a in _pool:
		if a.folder == "animas" and a.key == k and not a.visible:
			_pool.erase(a)
			a.position = p
			a.view = v
			a.visible = true
			a.faded = false
			a.appear = 1.0
			a.hop = 0.0
			return a
	_n += 1
	var an: Actor = m.actor("vida_%d" % _n, "animas", k, p / Main.T, v)
	an.set_meta("vida", true)   # sus golpes no son de un combate de verdad (main.al_golpear)
	return an

func _soltar(a: Actor) -> void:
	if a == null or not is_instance_valid(a):
		return
	a.visible = false
	a.path = []
	a.hop = 0.0
	m.ui.callar(a)
	if not _pool.has(a):
		_pool.append(a)

func _libre_junto(t: Vector2i, pref: Vector2i) -> Vector2i:
	for v in [pref, Vector2i(pref.y, pref.x), Vector2i(-pref.y, -pref.x), -pref, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var q: Vector2i = t + v
		if v != Vector2i.ZERO and R._pisable(q.x, q.y) and not prohibidas.has(q):
			return q
	return Vector2i(-999, -999)

func _sfx(a: Actor, n: String, db: float) -> void:
	if a and _lejos(a) < 8.0:
		m.sfx(n, db - _lejos(a) * 1.2)

# ================================================================ saludos
const SALUDO_MANANA := ["¡Buenos días!", "¡Buen día!", "Qué linda mañana.", "¡Hola! Madrugaste."]
const SALUDO_TARDE := ["¡Buenas tardes!", "¡Hola!", "¿Cómo va todo?", "¡Hola, entrenador!"]
const SALUDO_NOCHE := ["Buenas noches.", "¿Tan tarde por aquí?", "Cuidado en la oscuridad."]
const SALUDO_LLUVIA := ["¡Qué manera de llover!", "¡Te vas a mojar!", "¡Busca un techo!"]
const SALUDO_COMPA := ["¡Qué lindo tu {compa}!", "¡Hola, {compa}!", "Tu {compa} se ve feliz.", "¡Cuida bien a tu {compa}!"]
const SALUDO_MEDALLA := ["¡Tú venciste a {lider}!", "¡Vi tu medalla! Felicidades.", "¡El que le ganó a {lider}!"]
const SALUDO_NINO := ["¡Quiero un {compa} como el tuyo!", "¡Cuando sea grande seré entrenador!", "¡Hola! ¿Juegas?"]
const SALUDO_MAYOR := ["Ay, la juventud…", "Cuida bien a tu ánima.", "En mis tiempos…"]

func _saludo(g: Dictionary) -> String:
	var h := Reloj.hora()
	var pool: Array = []
	if Reloj.es_lluvia(_clima):
		pool.append_array(SALUDO_LLUVIA)
	elif h < 12.0 and h >= 6.0:
		pool.append_array(SALUDO_MANANA)
	elif h < 20.0 and h >= 12.0:
		pool.append_array(SALUDO_TARDE)
	else:
		pool.append_array(SALUDO_NOCHE)
	if j.comp and j.comp.visible:
		pool.append_array(SALUDO_COMPA)
	if _ultimo_lider() != "":
		pool.append_array(SALUDO_MEDALLA)
	var of: String = OFICIO.get(String(g.get("look", "")), "")
	if of == "nino":
		pool.append_array(SALUDO_NINO)
	elif of == "mayor":
		pool.append_array(SALUDO_MAYOR)
	return pool[rng.randi() % pool.size()]

## cuando pasas cerca, te miran; a veces te saludan
func _saludos(dt: float) -> void:
	for id in saludo_cd.keys():
		saludo_cd[id] = float(saludo_cd[id]) - dt
	for id in vuelve_vista.keys():
		var vv: Array = vuelve_vista[id]
		vv[0] = float(vv[0]) - dt
		if float(vv[0]) <= 0.0:
			var a0: Actor = m.A.get(id)
			if a0 and a0.path.is_empty() and not m.ui.dlg_on:
				a0.face(String(vv[1]))
			vuelve_vista.erase(id)
	if m.ui.dlg_on:
		return
	for g in m.L.get("gente", []):
		var a: Actor = m.A.get(g.id)
		if a == null or not a.visible or a.faded or float(saludo_cd.get(g.id, 0.0)) > 0.0:
			continue
		var lejos := _lejos(a)
		if lejos > 2.4:
			continue
		if g.has("entrenador"):
			if not j.flags.get(g.entrenador.flag, false):
				continue   # los que no has vencido te desafían (jugar.gd), no saludan
			var b = entren.get(g.id)
			if b != null and b.st in ["duelo"]:
				continue
		var s = R.est.get(g.id)
		if s != null and (s.ocupado or s.gone):
			continue
		if not a.path.is_empty():
			saludo_cd[g.id] = 2.0
			continue
		saludo_cd[g.id] = rng.randf_range(22.0, 40.0)
		var vista_antes: String = a.view
		a.face_to(j.P.position)
		a.hop = 0.0
		if s != null:
			s.mira = 3.0
		elif fijos.has(g.id) and not g.has("ruta"):
			vuelve_vista[g.id] = [3.5, vista_antes]
		if rng.randf() < 0.55:
			if g.has("entrenador"):
				_decir(a, ["¡Buen combate el de antes!", "¡La próxima te gano!", "Sigo entrenando, ¿eh?", "¡Revancha algún día!"][rng.randi() % 4])
			else:
				_decir(a, _saludo(g))
		elif rng.randf() < 0.4:
			a.show_emote("!" if rng.randf() < 0.3 else "♪", 1.2)

func _clima_cambia() -> void:
	var w := Reloj.clima_en(m.L)
	if w == _clima:
		return
	var antes := _clima
	_clima = w
	if not exterior:
		return
	var lluvia := Reloj.es_lluvia(w)
	if lluvia == Reloj.es_lluvia(antes):
		return
	var n := 0
	for id in libres:
		var s = R.est.get(id)
		if s == null or s.gone or not _en_vista(s.a):
			continue
		_decir(s.a, ["¡Se largó a llover!", "¡A casa, que llueve!", "¡Uy, mi ropa tendida!", "¡Corre!"][rng.randi() % 4] if lluvia else ["¡Salió el sol!", "¡Por fin paró!", "Qué rico huele después de la lluvia."][rng.randi() % 3])
		s.a.show_emote("!", 1.0)
		n += 1
		if n >= 2:
			break

# ================================================================ entrenadores
func _cerebro(g: Dictionary, a: Actor) -> void:
	var e: Dictionary = g.entrenador
	var k := String(e.equipo[0][0]) if e.has("equipo") and not e.equipo.is_empty() else "rabin"
	var nv := int(e.equipo[0][1]) if e.has("equipo") and not e.equipo.is_empty() else 10
	entren[g.id] = {"g": g, "a": a, "e": e, "k": k, "nv": nv, "orig": Vector2(float(g.x), float(g.y)) * Main.T,
		"vista": String(g.vista), "st": "vigila", "t": rng.randf_range(2.0, 7.0) / rapido, "pet": null, "path": [],
		"n": 0, "ojeo": rng.randf_range(2.0, 4.0), "lider": bool(e.get("lider", false))}

func _vencido(b: Dictionary) -> bool:
	return j.flags.get(b.e.flag, false)

func _pensar_entrenador(b: Dictionary, dt: float) -> void:
	var a: Actor = b.a
	if not is_instance_valid(a) or not a.visible or a.faded or b.lider:
		return
	var s := String(b.st)
	if s == "duelo" or s == "mira":
		return   # lo maneja el combate de práctica
	b.t = float(b.t) - dt
	match s:
		"vigila":
			# mira donde mira siempre; de vez en cuando echa un ojo a los lados
			b.ojeo = float(b.ojeo) - dt
			if float(b.ojeo) <= 0.0 and a.path.is_empty():
				b.ojeo = rng.randf_range(2.5, 5.0)
				if a.view == String(b.vista) and rng.randf() < 0.45:
					var lados := ["izq", "lado"] if b.vista in ["frente", "espalda"] else ["frente", "espalda"]
					a.face(lados[rng.randi() % 2])
				else:
					a.face(String(b.vista))
			if float(b.t) <= 0.0 and _lejos(a) < 16.0:
				_elegir_actividad(b)
		"entrena":
			_tick_entrena(b, dt)
		"busca":
			if _andar(b, dt):
				if int(b.n) > 0:
					b.n = int(b.n) - 1
					a.show_emote("?" if rng.randf() < 0.7 else "!", 1.3)
					if rng.randf() < 0.35:
						_decir(a, ["¿Dónde se habrá metido…?", "Aquí había huellas.", "¡Algo se movió!", "Shh… creo que hay uno cerca."][rng.randi() % 4])
					var z := _alrededor(Rutinas._casilla(a), 2)
					var pasto: Array = z.filter(func(t): return _ch(t) in [",", ";", "\"", "h", "G"] or _clase(t)[0] == "pasto")
					if not pasto.is_empty():
						_ir(b, pasto[rng.randi() % pasto.size()])
					b.t = 1.2
				else:
					b.st = "volver"
					_ir(b, Rutinas._casilla_de(b.orig))
			_tick_pet_sigue(b, dt)
		"descansa":
			if float(b.t) <= 0.0:
				_decir(a, ["¡Listo, a seguir!", "Bien, ¡de vuelta al trabajo!", "¿Seguimos?"][rng.randi() % 3], 2.0)
				b.st = "vigila"
				b.t = rng.randf_range(8.0, 16.0)
				_guardar_pet(b, true)
			elif fmod(float(b.t), 4.0) < dt * 1.01:
				var pet: Actor = b.pet
				if pet and is_instance_valid(pet):
					pet.show_emote("♥", 1.4)
					pet.hop = 3.0
					m.get_tree().create_timer(0.2).timeout.connect(func(): if is_instance_valid(pet): pet.hop = 0.0)
		"volver":
			if _andar(b, dt):
				var aqui: Vector2i = Rutinas._casilla(a)
				if aqui != Rutinas._casilla_de(b.orig):
					if not _ir(b, Rutinas._casilla_de(b.orig)):
						a.position = b.orig
				else:
					a.position = b.orig
					a.face(String(b.vista))
					b.st = "vigila"
					b.t = rng.randf_range(10.0, 20.0) / rapido
					if b.pet != null and rng.randf() < 0.6:
						_guardar_pet(b, true)
			_tick_pet_sigue(b, dt)

func _elegir_actividad(b: Dictionary) -> void:
	var a: Actor = b.a
	var r := rng.randf()
	_log("entrenador %s elige (r=%.2f)" % [b.g.id, r])
	var hay_pasto := exterior
	if r < 0.5 or not hay_pasto:
		# entrena a su ánima: ataques contra un punto frente a ella
		b.st = "entrena"
		b.n = rng.randi_range(4, 6)
		b.t = 1.2
		_sacar_pet(b)
		_decir(a, ["¡Sal, %s! ¡A entrenar!", "¡Vamos, %s!", "¡%s, hora de practicar!"][rng.randi() % 3] % _nombre_anima(b.k), 2.2)
		a.play("lanzar", true, 10.0)
	elif r < 0.78:
		b.st = "busca"
		b.n = rng.randi_range(2, 3)
		var z := _alrededor(Rutinas._casilla(a), 3)
		if z.is_empty():
			b.st = "vigila"
			b.t = 6.0
			return
		_ir(b, z[rng.randi() % z.size()])
		b["vel"] = 30.0
	else:
		b.st = "descansa"
		b.t = rng.randf_range(9.0, 14.0)
		_sacar_pet(b)
		a.face("frente")
		_decir(a, ["Descansemos un poco.", "Te lo ganaste, %s." % _nombre_anima(b.k), "Buen entrenamiento hoy."][rng.randi() % 3])

func _sacar_pet(b: Dictionary) -> void:
	if b.pet != null and is_instance_valid(b.pet) and b.pet.visible:
		return
	var a: Actor = b.a
	var t0: Vector2i = Rutinas._casilla(a)
	var dv: Vector2i = DIR.get(a.view, Vector2i(0, 1))
	var q := _libre_junto(t0, dv)
	if q.x < -100:
		q = t0
	var pet := _actor_anima(b.k, Rutinas.pos([q.x, q.y]) * Main.T, a.view)
	pet.appear = 0.0
	var tw: Tween = m.create_tween()
	tw.tween_property(pet, "appear", 1.0, 0.35)
	if _en_vista(pet):
		m.fx3.liberar(pet)
		_sfx(pet, "aparece", -12.0)
	b.pet = pet

func _guardar_pet(b: Dictionary, con_efecto: bool) -> void:
	var pet = b.get("pet")
	if pet == null or not is_instance_valid(pet):
		b.pet = null
		return
	if con_efecto and pet.visible and _en_vista(pet):
		m.fx3.liberar(pet)
	_soltar(pet)
	b.pet = null

func _tick_pet_sigue(b: Dictionary, _dt: float) -> void:
	var pet = b.get("pet")
	if pet == null or not is_instance_valid(pet) or not pet.visible:
		return
	_seguir(pet, b.a, 1.1)

## una ánima que sigue a alguien a cierta distancia (casillas)
## nadie entra al campo de combate: la mascota o la persona de paso que quedó adentro
## sale caminando por el borde más cercano
func _despejar_zona() -> void:
	var quien: Array = []
	for id in mascotas:
		quien.append(mascotas[id].a)
	for w in pasan:
		quien.append(w.a)
	for a in quien:
		if not is_instance_valid(a) or not a.visible:
			continue
		var p: Vector2 = a.position / Main.T
		if not R.en_zona(p):
			continue
		var z: Rect2 = R.zona
		var opciones := [
			[p.x - z.position.x, Vector2(z.position.x - 1.0, p.y)],
			[z.end.x - p.x, Vector2(z.end.x + 1.0, p.y)],
			[p.y - z.position.y, Vector2(p.x, z.position.y - 1.2)],
			[z.end.y - p.y, Vector2(p.x, z.end.y + 1.4)]]
		opciones.sort_custom(func(u, v): return u[0] < v[0])
		var fuera: Vector2 = opciones[0][1]
		for o in opciones:   # por un lado que quede en su misma terraza (sin trepar un escalón)
			if absf(m.mundo.alt(o[1].x, o[1].y) - m.mundo.alt(p.x, p.y)) < 0.1:
				fuera = o[1]
				break
		if a.path.size() == 1 and (a.path[0] / Main.T).distance_to(fuera) < 0.3:
			continue
		a.path = [fuera * Main.T]
		a.speed = 80.0
		a.run_action = "caminar"

func _seguir(pet: Actor, dueno: Actor, dist: float) -> void:
	if R.en_zona(pet.position / Main.T):
		return   # quedó dentro del campo de combate: primero sale (_despejar_zona)
	var d: Vector2 = dueno.position - pet.position
	var lej := (d / Main.T).length()
	if lej > dist + 0.35:
		var dir := d.normalized()
		var q := dueno.position - dir * dist * Main.T.x * 0.8
		if R.en_zona(q / Main.T) or R.en_zona((pet.position + q) / 2.0 / Main.T):
			return   # no cruza la zona del combate: espera
		pet.path = [q]
		pet.speed = maxf(dueno.speed * 1.05, 40.0) if lej < 3.0 else 90.0
		pet.run_action = "caminar"
	elif pet.path.is_empty() and lej < dist * 0.5:
		pet.face_to(dueno.position)

func _tick_entrena(b: Dictionary, dt: float) -> void:
	var a: Actor = b.a
	var pet = b.get("pet")
	if pet == null or not is_instance_valid(pet) or not pet.visible:
		b.st = "vigila"
		b.t = 8.0
		return
	if float(b.t) > 0.0:
		return
	if int(b.n) <= 0:
		pet.show_emote("♥", 1.4)
		_decir(a, ["¡Buen trabajo!", "¡Así se hace!", "¡Cada día más fuerte!", "Bien, descansa."][rng.randi() % 4], 2.2)
		b.st = "vigila"
		b.t = rng.randf_range(10.0, 18.0) / rapido
		m.get_tree().create_timer(2.5).timeout.connect(func(): if entren.has(b.g.id) and b.st == "vigila": _guardar_pet(b, true))
		return
	b.n = int(b.n) - 1
	b.t = rng.randf_range(1.9, 2.8)
	var dv: Vector2i = DIR.get(String(a.view), Vector2i(0, 1))
	pet.face(a.view)
	var mov := _ataque(pet, null, b.k, b.nv, pet.position + Vector2(dv) * Main.T * 2.2)
	if rng.randf() < 0.55:
		_decir(a, ["¡Ahora!", "¡Otra vez!", "¡Más fuerte!", "¡Eso es!", "¡Usa %s!" % mov, "¡Concéntrate!", "¡Bien!"][rng.randi() % 7], 1.6)
		a.play("lanzar", true, 12.0)

## un ataque de verdad de la especie (el mismo efecto que en combate), contra otra ánima o un punto
func _ataque(src: Actor, dst: Actor, k: String, nv: int, punto := Vector2.ZERO) -> String:
	var movs: Array = Jugar.movs_nivel(k, nv)
	var mv: String = String(movs[rng.randi() % movs.size()]) if not movs.is_empty() else "zarpazo"
	var nombre := String(Jugar.MOV.get(mv, [mv])[0])
	if not _en_vista(src):
		return nombre
	var vis := String(Jugar.VIS.get(mv, mv))
	if dst == null:   # contra un punto: blanco invisible
		if _blanco == null or not is_instance_valid(_blanco):
			_n += 1
			_blanco = m.actor("vida_blanco_%d" % _n, "animas", k, punto / Main.T, "frente")
			_blanco.set_meta("vida", true)
		_blanco.position = punto
		_blanco.visible = false
		dst = _blanco
	src.play("atacar" if vis in CERCA else "disparar", true, 11.0)
	var fx3: Efectos3D = m.fx3
	var A: Ataques = m.atq
	var db := -13.0 - _lejos(src) * 1.3
	match vis:
		"zarpazo", "garra_umbria":
			m.sfx("zarpazo", db); fx3.zarpazo(src, dst)
		"carga", "acometida":
			m.sfx("golpe", db); A.embestida(src, dst)
		"ascua", "lanzallamas":
			m.sfx("fuego", db); fx3.ascua(src, dst, 0.42)
		"colmillo":
			m.sfx("fuego", db); fx3.colmillo(src, dst)
		"brasas":
			m.sfx("fuego", db); A.lluvia_brasas(src, dst)
		"burbuja", "rocio":
			m.sfx("burbuja", db); fx3.burbuja(src, dst)
		"chorro", "remolino", "ola":
			m.sfx("chorro", db); fx3.chorro(src, dst, 0.7)
		"hoja", "raices", "esporas":
			m.sfx("lanzar", db); A.hoja_filo(src, dst)
		"rayo", "cadena":
			m.sfx("alerta", db); A.rayo(src, dst)
		"terremoto", "meteoro", "lanzarrocas":
			m.sfx("caer", db); A.meteoro(src, dst)
		"tornado", "rafaga":
			m.sfx("esquivar", db); A.tornado(src, dst)
		"enjambre":
			m.sfx("esquivar", db); A.enjambre(src, dst)
		"sombra":
			m.sfx("lanzar", db); A.bola_sombra(src, dst)
		"runa", "confusion":
			m.sfx("aparece", db); A.runa(src, dst)
		"coraza":
			m.sfx("caer", db); A.escudo(src, 1.0)
		"aura":
			m.sfx("fuego", db); fx3.aura(src, 1.0)
		_:
			m.sfx("golpe", db); A.embestida(src, dst)
	return nombre

# ================================================================ mascotas
## mapa grande (ciudad): más gente a la vez; en uno chico, menos, para que no se vea apiñado
func _grande() -> bool:
	return pueblo and int(m.L.get("w", 0)) * int(m.L.get("h", 0)) >= 900

func _mascotas() -> void:
	var cand: Array = []
	for id in libres:
		var g: Dictionary = j._g(id)
		if String(g.get("look", "")) in MASCOTA_LOOK:
			cand.append(id)
	cand.sort_custom(func(x, y): return hash(String(x) + str(Reloj.dia)) < hash(String(y) + str(Reloj.dia)))
	# con espacio: 1 mascota en pueblos chicos, 2 en ciudades grandes (antes 3: se veía apiñado)
	var n := mini(cand.size(), (2 if _grande() else 1) if pueblo else 1)
	for i in n:
		var id: String = cand[i]
		var s = R.est.get(id)
		if s == null:
			continue
		var k: String = SALVAJES[hash(id) % SALVAJES.size()]
		var pet := _actor_anima(k, s.a.position + Vector2(18, 6), s.a.view)
		pet.visible = s.a.visible
		mascotas[id] = {"a": pet, "k": k, "t": rng.randf_range(2.0, 5.0)}

func _tick_mascotas(dt: float) -> void:
	for id in mascotas:
		var ms: Dictionary = mascotas[id]
		var pet: Actor = ms.a
		var s = R.est.get(id)
		if s == null or not is_instance_valid(pet):
			continue
		var dueno: Actor = s.a
		if not dueno.visible or s.gone:
			if pet.visible:
				pet.visible = false
			continue
		if not pet.visible:   # sale de casa con su dueño
			pet.visible = true
			pet.position = dueno.position + Vector2(0, 8)
		_seguir(pet, dueno, 1.0)
		ms.t = float(ms.t) - dt
		if float(ms.t) <= 0.0 and pet.path.is_empty():
			ms.t = rng.randf_range(3.0, 7.0)
			var r := rng.randf()
			if r < 0.35:   # salta de gusto
				pet.hop = 4.0
				m.get_tree().create_timer(0.18).timeout.connect(func(): if is_instance_valid(pet): pet.hop = 0.0)
			elif r < 0.55:
				pet.show_emote("♥" if _lejos(pet) > 1.5 else "♪", 1.3)
			elif r < 0.8:
				pet.face(["izq", "lado", "frente"][rng.randi() % 3])
			elif _lejos(pet) < 2.0 and j.comp and j.comp.visible:   # saluda a tu ánima
				pet.face_to(j.comp.position)
				pet.show_emote("!", 1.0)

# ================================================================ conversaciones
## [condición, líneas alternadas entre quien llega (A) y quien espera (B)]
const CHARLAS := [
	["", ["¿Viste el cielo hoy?", "¡Sí, está precioso!", "Días así dan ganas de salir."]],
	["", ["¿Qué vas a cocinar hoy?", "Sopa de bayas, como siempre.", "¡Guárdame un plato!"]],
	["", ["Ayer vi un {anima} cerca del camino.", "¿En serio? ¡Qué suerte!", "Salió corriendo apenas me vio."]],
	["", ["Dicen que en la hierba alta hay ánimas alfa.", "Yo no me acerco ni loco.", "Dicen que brillan rojo…"]],
	["", ["¿Cómo sigue tu espalda?", "Mejor. Fui al Centro Ánima.", "¿Ahí curan personas?", "No, pero la enfermera es muy amable."]],
	["", ["Me encanta vivir en {pueblo}.", "A mí también. Es tranquilo.", "Demasiado tranquilo a veces…"]],
	["", ["Mi ánima no quiere comer.", "Prueba con bayas dulces.", "¡Buena idea, gracias!"]],
	["", ["¿Tú crees en las ánimas legendarias?", "Mi abuela decía que vio una.", "¡Todas las abuelas dicen eso!"]],
	["", ["Se me perdió la llave otra vez.", "¿Miraste en tu bolsillo?", "…Ah. Aquí estaba."]],
	["", ["¿Supiste que abrieron una tienda nueva?", "¿Venden bayas?", "¡Y esferas a buen precio!"]],
	["", ["Este año las flores salieron preciosas.", "Es por tanta lluvia.", "Pues que llueva más, entonces."]],
	["", ["¿Vas a ir a la feria?", "¡Claro! No me la pierdo.", "Dicen que habrá combates de exhibición."]],
	["sin_medallas", ["¿Supiste del entrenador nuevo?", "¿El que anda con un {compa}?", "¡Ese! Dicen que quiere ser campeón."]],
	["medallas", ["¡{lider} perdió una medalla!", "¿Quién le ganó?", "Alguien que anda con un {compa}."]],
	["medallas", ["¿Viste pasar al que venció a {lider}?", "¡Sí! Parecía muy tranquilo.", "Así son los buenos entrenadores."]],
	["medallas", ["Dicen que hay grietas raras por la región.", "Adentro hay tesoros, ¿no?", "Y ánimas muy fuertes. Mejor ni ir."]],
	["manana", ["¡Madrugaste!", "El pan sale a esta hora. ¡No me lo pierdo!"]],
	["manana", ["¿Dormiste bien?", "Como un {anima}.", "¡Ja! Esos duermen todo el día."]],
	["tarde", ["Qué rápido se pasó el día.", "Ya casi es hora de cenar.", "Mmm, ¿qué habrá hoy?"]],
	["noche", ["¿Escuchas eso?", "Son ánimas nocturnas.", "Me dan un poco de miedo…", "Tranquila, son inofensivas."]],
	["noche", ["Mira las luciérnagas.", "¡Qué bonitas!", "Dicen que traen buena suerte."]],
	["noche", ["Ya es tarde, me voy a dormir.", "Que descanses. ¡Hasta mañana!"]],
	["lluvia", ["¡Qué aguacero!", "Las ánimas de agua estarán felices.", "Y mis tomates también."]],
	["lluvia", ["Olvidé el paraguas.", "¡Corre, que se larga más fuerte!"]],
	["ninos", ["¡Juguemos a los entrenadores!", "¡Yo soy el campeón!", "¡No vale, siempre eres tú!"]],
	["ninos", ["¿Cuál ánima te gusta más?", "¡{anima}! ¿Y a ti?", "¡{compa}, como el del entrenador nuevo!"]],
	["ninos", ["¡Pillaste!", "¡No vale, no estaba jugando!", "¡Sí estabas!"]],
	["puerto", ["¿Salió buena la pesca?", "Solo un par de peces.", "Mañana será mejor."]],
	["capitulo2", ["¿Viste la torre a lo lejos?", "Dicen que alguien se instaló ahí.", "Desde entonces el cielo está raro."]],
	["interior", ["¿Quieres té?", "Sí, por favor. Con miel.", "Ya mismo lo preparo."]],
	["interior", ["¿Ordenaste tu pieza?", "Casi…", "Eso es un no."]],
]

func _condicion(c: String, ga: Dictionary, gb: Dictionary) -> bool:
	var h := Reloj.hora()
	match c:
		"": return true
		"sin_medallas": return _ultimo_lider() == "" and j.comp != null
		"medallas": return _ultimo_lider() != ""
		"manana": return h >= 6.0 and h < 11.0
		"tarde": return h >= 16.0 and h < 20.0
		"noche": return h >= 20.0 or h < 5.0
		"lluvia": return Reloj.es_lluvia(_clima)
		"ninos": return OFICIO.get(String(ga.look), "") == "nino" and OFICIO.get(String(gb.look), "") == "nino"
		"puerto": return String(m.L.get("id", "")) == "puerto_marea"
		"capitulo2": return j.flags.get("chapter1_done", false)
		"interior": return not exterior
	return false

func _tick_conv(dt: float) -> void:
	for id in conv_cd.keys():
		conv_cd[id] = float(conv_cd[id]) - dt
	for c in conv.duplicate():
		_paso_conv(c, dt)
	conv_t -= dt
	if conv_t > 0.0 or conv.size() >= (2 if _grande() else 1) or not duelo.is_empty():
		return
	conv_t = rng.randf_range(7.0, 14.0)
	_empezar_conv()

func _empezar_conv() -> void:
	var cand: Array = []
	for id in libres:
		if _disponible(id) and _lejos(R.est[id].a) < 11.0 and float(conv_cd.get(id, 0.0)) <= 0.0:
			cand.append(id)
	if cand.size() < 2:
		return
	cand.shuffle()
	for ia in cand:
		for ib in cand:
			if ia == ib:
				continue
			var sa: Dictionary = R.est[ia]
			var sb: Dictionary = R.est[ib]
			var d: float = (sa.a.position - sb.a.position).length() / Main.T.x
			if d < 1.2 or d > 7.0:
				continue
			var tb: Vector2i = Rutinas._casilla(sb.a)
			var ta: Vector2i = Rutinas._casilla(sa.a)
			var dv := Vector2i(signi(ta.x - tb.x), 0) if absi(ta.x - tb.x) >= absi(ta.y - tb.y) else Vector2i(0, signi(ta.y - tb.y))
			var meta := _libre_junto(tb, dv)
			if meta.x < -100:
				continue
			var w := {"a": sa.a, "path": [], "vel": 34.0}
			if not _ir(w, meta):
				continue
			var ga: Dictionary = sa.g
			var gb: Dictionary = sb.g
			var ops: Array = []
			for ch in CHARLAS:
				if _condicion(String(ch[0]), ga, gb):
					ops.append(ch[1])
					if String(ch[0]) != "":   # las del momento, más probables
						ops.append(ch[1])
			var lineas: Array = ops[rng.randi() % ops.size()]
			sa.ocupado = true
			sb.ocupado = true
			sa.a.hop = 0.0
			sb.a.hop = 0.0
			_log("conversan %s y %s: %s" % [ga.id, gb.id, lineas[0]])
			conv.append({"sa": sa, "sb": sb, "w": w, "fase": "ir", "t": 0.0, "i": 0, "lineas": lineas})
			return

func _paso_conv(c: Dictionary, dt: float) -> void:
	var sa: Dictionary = c.sa
	var sb: Dictionary = c.sb
	if not is_instance_valid(sa.a) or not is_instance_valid(sb.a) or sa.parado or sb.parado or m.ui.dlg_on:
		_fin_conv(c)
		return
	var a: Actor = sa.a
	var b: Actor = sb.a
	c.t = float(c.t) + dt
	match String(c.fase):
		"ir":
			if (a.position - b.position).length() < Main.T.x * 3.0 and b.path.is_empty():
				b.face_to(a.position)
			if _andar(c.w, dt) or float(c.t) > 12.0:
				if (a.position - b.position).length() > Main.T.x * 1.6:
					_fin_conv(c)
					return
				a.face_to(b.position)
				b.face_to(a.position)
				if rng.randf() < 0.5:
					b.show_emote("!", 0.9)
				c.fase = "hablar"
				c.t = 1.0
		"hablar":
			if float(c.t) < 2.9:
				return
			c.t = 0.0
			var lineas: Array = c.lineas
			var i := int(c.i)
			if i >= lineas.size():
				var r := rng.randf()
				if r < 0.4:
					a.show_emote("♪", 1.2)
				elif r < 0.7:
					b.show_emote("♥", 1.2)
				_fin_conv(c)
				return
			_decir(a if i % 2 == 0 else b, String(lineas[i]), 2.8)
			c.i = i + 1

func _fin_conv(c: Dictionary) -> void:
	conv.erase(c)
	for k in ["sa", "sb"]:
		var s: Dictionary = c[k]
		conv_cd[String(s.g.id)] = rng.randf_range(30.0, 60.0)
		s.ocupado = false
		s.wait = rng.randf_range(1.5, 3.0)
		s.path = []
		s.step = null

# ================================================================ combates de práctica
## dos entrenadores (o, en los pueblos, dos vecinos con mascota) pelean un rato; la gente mira
func _duelistas() -> Array:
	var out: Array = []
	for id in entren:
		var b: Dictionary = entren[id]
		if b.st == "vigila" and not b.lider and is_instance_valid(b.a) and b.a.visible and not b.a.faded and b.a.path.is_empty():
			out.append({"a": b.a, "k": b.k, "nv": b.nv, "b": b, "nombre": _nom(b.g)})
	for id in mascotas:
		if _disponible(id):
			var s: Dictionary = R.est[id]
			out.append({"a": s.a, "k": mascotas[id].k, "nv": 8, "s": s, "ms": mascotas[id], "nombre": _nom(s.g)})
	return out

func _tick_duelo(dt: float) -> void:
	if not duelo.is_empty():
		_paso_duelo(dt)
		return
	duelo_t -= dt
	if duelo_t > 0.0 or not escena.is_empty():
		return
	duelo_t = rng.randf_range(35.0, 70.0)
	var ds := _duelistas()
	ds.shuffle()
	for x in ds:
		for y in ds:
			if x == y:
				continue
			var ax: Actor = x.a
			var ay: Actor = y.a
			var d: float = (ax.position - ay.position).length() / Main.T.x
			if d > 16.0 or _lejos(ax) > 14.0 or _lejos(ay) > 14.0:
				continue
			if _empezar_duelo(x, y):
				return

func _empezar_duelo(x: Dictionary, y: Dictionary) -> bool:
	var ax: Actor = x.a
	var ay: Actor = y.a
	var mid := (Rutinas._casilla(ax) + Rutinas._casilla(ay)) / 2
	# dos puestos a 2 casillas del centro, en horizontal (o vertical si no cabe)
	var px := Vector2i(-999, 0)
	var py := Vector2i(-999, 0)
	var yo_t := Vector2(j.P.position / Main.T)
	var offs: Array = []
	for r in range(0, 5):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r:
					offs.append(Vector2i(dx, dy))
	for eje in [Vector2i(1, 0), Vector2i(0, 1)]:
		for off in offs:
			var c: Vector2i = mid + off
			var p1: Vector2i = c - eje * 2
			var p2: Vector2i = c + eje * 2
			var ok := true
			for t in [p1, p2, c - eje, c + eje, c]:
				# lejos de ti: lo miras desde un costado, no quedas en medio
				if not R._pisable(t.x, t.y) or prohibidas.has(t) or (Vector2(t) + Vector2(0.5, 0.7) - yo_t).length() < 2.6:
					ok = false
			if ok:
				px = p1
				py = p2
				break
		if px.x > -999:
			break
	if px.x <= -999:
		return false
	var wx := {"a": ax, "path": [], "vel": 40.0}
	var wy := {"a": ay, "path": [], "vel": 40.0}
	if not _ir(wx, px) or not _ir(wy, py):
		return false
	for q in [x, y]:
		if q.has("b"):
			q.b.st = "duelo"
			_guardar_pet(q.b, true)
		else:
			q.s.ocupado = true
	var centro := Rutinas.pos([mid.x, mid.y]) * Main.T
	_log("combate de práctica: %s contra %s" % [x.nombre, y.nombre])
	duelo = {"x": x, "y": y, "wx": wx, "wy": wy, "fase": "ir", "t": 0.0, "n": 0, "c": centro, "px": null, "py": null,
		"hx": 3, "hy": 3, "curiosos": []}
	_decir(ax, ["¡Oye, %s! ¿Un combate de práctica?", "¡%s! ¿Practicamos?", "%s, ¡te reto!"][rng.randi() % 3] % String(y.nombre), 2.6)
	m.get_tree().create_timer(1.4).timeout.connect(func(): if not duelo.is_empty(): _decir(ay, ["¡Cuando quieras!", "¡Dale!", "¡Prepárate!"][rng.randi() % 3], 2.2))
	_llamar_curiosos(centro)
	return true

func _llamar_curiosos(centro: Vector2) -> void:
	var ct := Vector2i(int(centro.x / Main.T.x), int(centro.y / Main.T.y - 0.2))
	var puestos: Array = []
	for off in [Vector2i(0, 3), Vector2i(-2, 3), Vector2i(2, 3), Vector2i(0, -2), Vector2i(-3, -2), Vector2i(3, -2)]:
		var q: Vector2i = ct + off
		if R._pisable(q.x, q.y) and not prohibidas.has(q) and q != Rutinas._casilla(j.P):
			puestos.append(q)
	var n := 0
	for id in libres:
		if n >= puestos.size() or n >= 3:
			break
		if not _disponible(id) or mascotas.has(id):
			continue
		var s: Dictionary = R.est[id]
		if (s.a.position - centro).length() / Main.T.x > 9.0:
			continue
		var w := {"a": s.a, "path": [], "vel": 44.0}
		if not _ir(w, puestos[n]):
			continue
		s.ocupado = true
		duelo.curiosos.append({"s": s, "w": w})
		n += 1
	# también los entrenadores que estén cerca se quedan mirando
	for id in entren:
		var b: Dictionary = entren[id]
		if b.st == "vigila" and b.a != duelo.x.a and b.a != duelo.y.a and (b.a.position - centro).length() / Main.T.x < 8.0:
			b.st = "mira"
			b.a.face_to(centro)

func _paso_duelo(dt: float) -> void:
	var x: Dictionary = duelo.x
	var y: Dictionary = duelo.y
	var ax: Actor = x.a
	var ay: Actor = y.a
	if not is_instance_valid(ax) or not is_instance_valid(ay) or m.ui.dlg_on:
		_fin_duelo(false)
		return
	duelo.t = float(duelo.t) + dt
	for cu in duelo.curiosos:
		var s: Dictionary = cu.s
		if _andar(cu.w, dt) and s.a.path.is_empty():
			s.a.face_to(duelo.c)
			if rng.randf() < dt * 0.25:
				s.a.show_emote(["!", "♪", "♥"][rng.randi() % 3], 1.2)
	match String(duelo.fase):
		"ir":
			var lx := _andar(duelo.wx, dt)
			var ly := _andar(duelo.wy, dt)
			if (lx and ly) or float(duelo.t) > 14.0:
				ax.face_to(ay.position)
				ay.face_to(ax.position)
				ax.play("lanzar", true, 10.0)
				ay.play("lanzar", true, 10.0)
				var dv := (ay.position - ax.position).normalized()
				duelo.px = _actor_anima(String(x.k), ax.position + dv * Main.T.x * 1.1, ax.view)
				duelo.py = _actor_anima(String(y.k), ay.position - dv * Main.T.x * 1.1, ay.view)
				for p in [duelo.px, duelo.py]:
					var pa: Actor = p
					if x.has("ms") and pa == duelo.px:
						x.ms.a.visible = false
					if y.has("ms") and pa == duelo.py:
						y.ms.a.visible = false
					if _en_vista(pa):
						m.fx3.liberar(pa)
				_sfx(ax, "aparece", -10.0)
				duelo.fase = "pelea"
				duelo.t = -0.6
		"pelea":
			if float(duelo.t) < 1.5:
				return
			duelo.t = rng.randf_range(-0.2, 0.3)
			var px: Actor = duelo.px
			var py: Actor = duelo.py
			var turno_x := int(duelo.n) % 2 == 0
			duelo.n = int(duelo.n) + 1
			var src: Actor = px if turno_x else py
			var dst: Actor = py if turno_x else px
			var yo: Dictionary = x if turno_x else y
			src.face_to(dst.position)
			var mov := _ataque(src, dst, String(yo.k), int(yo.nv))
			var otro: Dictionary = y if turno_x else x
			if rng.randf() < 0.45:
				_decir(yo.a, ["¡Ahora, %s!" % mov, "¡Usa %s!" % mov, "¡Vamos!", "¡Con todo!"][rng.randi() % 4], 1.6)
			elif rng.randf() < 0.5:
				_decir(otro.a, ["¡Esquiva!", "¡Aguanta!", "¡No te rindas!", "¡Cuidado!"][rng.randi() % 4], 1.6)
			# el otro recibe: destello y un saltito hacia atrás (a veces esquiva)
			var esquiva := rng.randf() < 0.22
			m.get_tree().create_timer(0.5).timeout.connect(func():
				if not is_instance_valid(dst):
					return
				if esquiva:
					dst.hop = 6.0
					dst.show_emote("!", 0.7)
				else:
					dst.flash = 1.0
					dst.hop = 2.0
				m.get_tree().create_timer(0.2).timeout.connect(func(): if is_instance_valid(dst): dst.hop = 0.0))
			if not esquiva:
				if turno_x:
					duelo.hy = int(duelo.hy) - 1
				else:
					duelo.hx = int(duelo.hx) - 1
			if int(duelo.hx) <= 0 or int(duelo.hy) <= 0 or int(duelo.n) > 12:
				duelo.fase = "fin"
				duelo.t = -0.9
		"fin":
			if float(duelo.t) < 0.0:
				return
			var gana_x := int(duelo.hx) >= int(duelo.hy)
			var ganador: Dictionary = x if gana_x else y
			var perdedor: Dictionary = y if gana_x else x
			var pp: Actor = duelo.py if gana_x else duelo.px
			var pg: Actor = duelo.px if gana_x else duelo.py
			if is_instance_valid(pp):   # el que perdió cae
				var tw: Tween = m.create_tween()
				tw.tween_property(pp, "appear", 0.0, 0.5)
				pp.show_emote("…", 1.0)
			if is_instance_valid(pg):
				pg.show_emote("♪", 1.4)
				pg.hop = 5.0
				m.get_tree().create_timer(0.2).timeout.connect(func(): if is_instance_valid(pg): pg.hop = 0.0)
			_decir(ganador.a, ["¡Ganamos!", "¡Así se hace!", "¡Sí! ¡Buen trabajo!"][rng.randi() % 3], 2.4)
			m.get_tree().create_timer(1.2).timeout.connect(func(): if is_instance_valid(perdedor.a): _decir(perdedor.a, ["¡Casi! La próxima es mía.", "Buen combate.", "Uf… me ganaste."][rng.randi() % 3], 2.4))
			for cu in duelo.curiosos:
				cu.s.a.show_emote("♥", 1.4)
			# si estabas mirando y el ganador no te ha vencido, te desafía
			var reto: bool = ganador.has("b") and not _vencido(ganador.b) and _lejos(ganador.a) < 7.0 and not j.equipo.is_empty()
			var gb: Dictionary = ganador.get("b", {})
			m.get_tree().create_timer(2.6).timeout.connect(func():
				_fin_duelo(true)
				if reto and j.estado == "mundo" and not pausado and is_instance_valid(gb.a):
					m.ui.charla(gb.a, "¡Oye, tú! ¿Viste eso? ¡Ahora contra ti!", 2.0)
					j._retado(gb.g, gb.a))
			duelo.fase = "cierre"

func _fin_duelo(con_efecto: bool) -> void:
	if duelo.is_empty():
		return
	var d := duelo
	duelo = {}
	for p in [d.get("px"), d.get("py")]:
		if p != null and is_instance_valid(p):
			if con_efecto and p.visible and _en_vista(p):
				m.fx3.liberar(p)
			p.appear = 1.0
			_soltar(p)
	for q in [d.x, d.y]:
		if q.has("b"):
			q.b.st = "volver"
			_ir(q.b, Rutinas._casilla_de(q.b.orig))
			q.b.t = 0.0
		else:
			q.s.ocupado = false
			q.s.wait = 1.0
			q.s.path = []
			q.s.step = null
	for cu in d.curiosos:
		cu.s.ocupado = false
		cu.s.wait = rng.randf_range(0.5, 2.0)
		cu.s.path = []
		cu.s.step = null
	for id in entren:
		if entren[id].st == "mira":
			entren[id].st = "volver"
			_ir(entren[id], Rutinas._casilla_de(entren[id].orig))

# ================================================================ gente de paso
func _tick_pasan(dt: float) -> void:
	for p in pasan.duplicate():
		var a: Actor = p.a
		if not is_instance_valid(a):
			pasan.erase(p)
			continue
		if _andar(p, dt):
			if p.get("puerta", false):
				_sfx(a, "puerta", -14.0)
			_soltar(a)
			pasan.erase(p)
			continue
		if not p.get("saludo", false) and _lejos(a) < 2.2 and not m.ui.dlg_on:
			p["saludo"] = true
			if rng.randf() < 0.6:
				_decir(a, _saludo({"look": a.key}), 2.2)
	pasan_t -= dt
	var h := Reloj.hora()
	if pasan_t > 0.0 or h < 7.0 or h > 20.5 or Reloj.es_lluvia(_clima) or not exterior:
		return
	pasan_t = rng.randf_range(22.0, 45.0) if pueblo else rng.randf_range(40.0, 80.0)
	if pasan.size() >= (2 if _grande() else 1):
		return
	var ops: Array = []   # [desde, hasta, sale_de_puerta, entra_a_puerta]
	if pueblo and puertas.size() >= 2:
		var p1: Vector2i = puertas[rng.randi() % puertas.size()]
		var p2: Vector2i = puertas[rng.randi() % puertas.size()]
		if p1 != p2:
			ops.append([p1, p2, true, true])
	if bordes.size() >= 2:
		var b1: Vector2i = bordes[rng.randi() % bordes.size()]
		var b2: Vector2i = bordes[rng.randi() % bordes.size()]
		if Vector2(b1 - b2).length() > 6.0:
			ops.append([b1, b2, false, false])
		if pueblo and not puertas.is_empty():
			ops.append([b1, puertas[rng.randi() % puertas.size()], false, true])
			ops.append([puertas[rng.randi() % puertas.size()], b1, true, false])
	if ops.is_empty():
		return
	var op: Array = ops[rng.randi() % ops.size()]
	_log("pasa alguien: %s -> %s" % [op[0], op[1]])
	var desde: Vector2i = op[0]
	var inicio := desde + Vector2i(0, 1) if op[2] else desde
	if not R._pisable(inicio.x, inicio.y):
		return
	var look: String = PASO_LOOK[rng.randi() % PASO_LOOK.size()]
	var a := _actor_gente(look, Rutinas.pos([inicio.x, inicio.y]) * Main.T)
	var w := {"a": a, "path": [], "vel": rng.randf_range(32.0, 44.0), "puerta": op[3], "nombre": PASO_NOMBRE[rng.randi() % PASO_NOMBRE.size()]}
	if not _ir(w, op[1]) or w.path.size() < 4:
		_soltar(a)
		return
	if op[2]:
		_sfx(a, "puerta", -14.0)
	pasan.append(w)

func _actor_gente(look: String, p: Vector2) -> Actor:
	for a in _pool:
		if a.folder == "gente" and a.key == look and not a.visible:
			_pool.erase(a)
			a.position = p
			a.visible = true
			a.faded = false
			return a
	_n += 1
	return m.actor("vida_%d" % _n, "gente", look, p / Main.T, "frente")

## la gente de paso no se atraviesa
func bloquea(p: Vector2) -> bool:
	for w in pasan:
		var a: Actor = w.a
		if a.visible and (a.position / Main.T - p).length() < 0.45:
			return true
	return false

## ¿hay alguien de paso frente a ti? (para hablarle con A)
func de_paso_cerca(p: Vector2) -> Dictionary:
	for w in pasan:
		var a: Actor = w.a
		if a.visible and (a.position / Main.T - p).length() < 1.4:
			return w
	return {}

func hablar_de_paso(w: Dictionary) -> void:
	var a: Actor = w.a
	w.path = []
	a.path = []
	a.face_to(j.P.position)
	var lineas := ["Voy apurado, ¡después hablamos!", "¡Lindo día para pasear!", "Voy a ver a mi familia.", "¿Conoces %s? ¡Es precioso!" % String(m.L.get("nombre", "este lugar")), "Dicen que por la ruta hay ánimas raras."]
	await m.ui.say(String(w.nombre), lineas[rng.randi() % lineas.size()])
	# sigue su camino
	var fin: Vector2i = Rutinas._casilla(a)
	if not puertas.is_empty():
		fin = puertas[rng.randi() % puertas.size()]
		w["puerta"] = true
	elif not bordes.is_empty():
		fin = bordes[rng.randi() % bordes.size()]
	_ir(w, fin)

# ================================================================ escenas al azar
func _tick_escena(dt: float) -> void:
	if not escena.is_empty():
		_paso_escena(dt)
		return
	escena_t -= dt
	if escena_t > 0.0 or not duelo.is_empty() or not exterior:
		return
	escena_t = rng.randf_range(45.0, 90.0)
	var h := Reloj.hora()
	if h < 7.0 or h > 20.0 or Reloj.es_lluvia(_clima):
		return
	var ops := ["escapada", "musico", "pesca"]
	ops.shuffle()
	if OS.get_environment("VIDA_ESCENA") != "":
		ops = [OS.get_environment("VIDA_ESCENA")]
	for op in ops:
		if _empezar_escena(op):
			return

func _empezar_escena(op: String) -> bool:
	_log("intenta escena " + op)
	match op:
		"escapada":   # el ánima de un niño se escapa y él la persigue
			for id in libres:
				var g: Dictionary = j._g(id)
				var s0 = R.est.get(id)
				if OFICIO.get(String(g.look), "") != "nino" or s0 == null or s0.gone or s0.ocupado or s0.parado or not s0.a.visible or _lejos(s0.a) > 10.0:
					continue
				var s: Dictionary = s0
				s.a.path = []
				var z := _alrededor(Rutinas._casilla(s.a), 2)
				if z.is_empty():
					continue
				var t0: Vector2i = z[rng.randi() % z.size()]
				var k: String
				var an: Actor
				if mascotas.has(id):   # la que se escapa es su propia mascota
					k = String(mascotas[id].k)
					an = mascotas[id].a
					mascotas.erase(id)
				else:
					k = SALVAJES[rng.randi() % SALVAJES.size()]
					an = _actor_anima(k, Rutinas.pos([t0.x, t0.y]) * Main.T, "frente")
				s.ocupado = true
				escena = {"tipo": "escapada", "s": s, "an": an, "k": k, "t": 0.0, "w": {"a": s.a, "path": [], "vel": 50.0},
					"wa": {"a": an, "path": [], "vel": 62.0}, "casa": Rutinas._casilla(s.a), "fase": "huye", "re": 0.0}
				_decir(s.a, ["¡%s, espera!", "¡No, %s! ¡Vuelve!", "¡Se escapó %s!"][rng.randi() % 3] % _nombre_anima(k), 2.4)
				s.a.show_emote("!", 1.0)
				return true
		"musico":   # alguien toca en la plaza y la gente se junta a escuchar
			if not pueblo:
				return false
			var plaza := _plaza()
			if plaza.x < -100:
				return false
			_log("plaza en %s" % plaza)
			for id in libres:
				var g: Dictionary = j._g(id)
				if not String(g.look) in ["artist", "girl", "lass", "oldman", "sailor", "chica", "hiker"] or not _disponible(id):
					continue
				var s: Dictionary = R.est[id]
				if _lejos(s.a) > 14.0:
					continue
				var w := {"a": s.a, "path": [], "vel": 38.0}
				if not _ir(w, plaza):
					_log("músico %s no llega a la plaza" % id)
					continue
				s.ocupado = true
				escena = {"tipo": "musico", "s": s, "w": w, "fase": "ir", "t": 0.0, "plaza": plaza, "publico": []}
				return true
		"pesca":   # un pescador en la orilla saca algo
			for id in libres + fijos:
				var s = R.est.get(id)
				if s == null or s.gone or s.ocupado or not s.a.path.is_empty() or _lejos(s.a) > 10.0:
					continue
				var st = s.step if s.step is Dictionary else s.slot
				if not (st is Dictionary) or String(st.get("act", "")) != "fish":
					continue
				s.ocupado = true
				escena = {"tipo": "pesca", "s": s, "t": 0.0, "fase": "pica"}
				s.a.show_emote("!", 1.2)
				_decir(s.a, ["¡Picó uno!", "¡Algo tira fuerte!", "¡Pesqué algo!"][rng.randi() % 3], 2.0)
				return true
	return false

## la casilla más central del camino (la plaza del pueblo)
func _plaza() -> Vector2i:
	var rows: Array = m.L.rows
	var c := Vector2(float(m.L.w) / 2.0, float(m.L.h) / 2.0)
	var mejor := Vector2i(-999, -999)
	var md := 999.0
	for y in rows.size():
		for x in String(rows[y]).length():
			var t := Vector2i(x, y)
			if String(rows[y])[x] != ":" or prohibidas.has(t) or _holgura(t) < 7:
				continue
			var d := (Vector2(t) - c).length()
			if d < md:
				md = d
				mejor = t
	return mejor

func _paso_escena(dt: float) -> void:
	if float(escena.t) == 0.0:
		_log("escena %s con %s" % [escena.tipo, escena.s.g.id])
	escena.t = float(escena.t) + dt
	var s: Dictionary = escena.s
	if not is_instance_valid(s.a) or s.parado or (m.ui.dlg_on and escena.get("fase") != "gracias"):
		_fin_escena()
		return
	match String(escena.tipo):
		"escapada":
			_paso_escapada(dt)
		"musico":
			_paso_musico(dt)
		"pesca":
			_paso_pesca(dt)

func _paso_escapada(dt: float) -> void:
	var s: Dictionary = escena.s
	var an: Actor = escena.an
	var nino: Actor = s.a
	match String(escena.fase):
		"huye":
			# el ánima corre a casillas al azar; el niño la persigue
			if _andar(escena.wa, dt):
				var z := _alrededor(Rutinas._casilla(an), 4)
				z = z.filter(func(t): return Vector2(t - Vector2i(escena.casa)).length() < 8.0)
				if not z.is_empty():
					_ir(escena.wa, z[rng.randi() % z.size()])
				an.hop = 4.0
				m.get_tree().create_timer(0.15).timeout.connect(func(): if is_instance_valid(an): an.hop = 0.0)
			escena.re = float(escena.re) - dt
			if float(escena.re) <= 0.0:
				escena.re = 1.2
				_ir(escena.w, Rutinas._casilla(an))
				if rng.randf() < 0.35:
					_decir(nino, ["¡Vuelve aquí!", "¡Espérame!", "¡Por favor, para!", "¡%s!" % _nombre_anima(escena.k)][rng.randi() % 4], 1.8)
			_andar(escena.w, dt)
			# si tú la alcanzas, se detiene
			if (an.position - j.P.position).length() < Main.T.x * 0.9 and j.estado == "mundo":
				an.path = []
				escena.wa.path = []
				an.show_emote("!", 1.0)
				an.face_to(j.P.position)
				escena.fase = "atrapada"
				_ir(escena.w, _libre_junto(Rutinas._casilla(j.P), Vector2i(1, 0)))
				return
			if float(escena.t) > 40.0 or (nino.position - an.position).length() < Main.T.x * 0.8 and float(escena.t) > 8.0:
				# la alcanza él solo
				an.path = []
				escena.wa.path = []
				_decir(nino, ["¡Te tengo!", "¡Por fin! No te vuelvas a ir.", "¡Uf, te alcancé!"][rng.randi() % 3], 2.2)
				an.show_emote("♥", 1.4)
				escena.fase = "fin"
				escena.t = 0.0
		"atrapada":
			_andar(escena.w, dt)
			if escena.w.path.is_empty() and nino.path.is_empty():
				escena.fase = "gracias"
				_agradecer()
		"fin":
			if float(escena.t) > 2.0:
				_fin_escena()

func _agradecer() -> void:
	var s: Dictionary = escena.s
	var nino: Actor = s.a
	var an: Actor = escena.an
	nino.face_to(j.P.position)
	j._set_estado("dialogo")
	j.P.play("reposo")
	j.P.face_to(nino.position)
	var nombre := _nom(s.g)
	await m.ui.say(nombre, "¡Gracias! ¡Atrapaste a mi %s! Siempre se me escapa." % _nombre_anima(escena.k))
	var hoy := "vida_premio_%d" % Reloj.dia
	if not j.flags.get(hoy, false):
		j.flags[hoy] = true
		var premio: String = ["pocion", "baya", "esfera", "superpocion"][rng.randi() % 4]
		j.dar(premio)
		m.sfx("aparece", -8.0)
		await m.ui.say("", "%s te da %s." % [nombre, j.nombre_objeto(premio)])
	else:
		await m.ui.say(nombre, "¡Eres muy rápido! Cuando sea grande quiero ser como tú.")
	await m.ui.close_dialog()
	if j.estado == "dialogo":
		j._set_estado("mundo")
	if is_instance_valid(an):
		an.show_emote("♥", 1.4)
	escena.fase = "fin"
	escena.t = 0.0

func _paso_musico(dt: float) -> void:
	var s: Dictionary = escena.s
	var mu: Actor = s.a
	match String(escena.fase):
		"ir":
			if _andar(escena.w, dt) or float(escena.t) > 20.0:
				mu.face("frente")
				escena.fase = "toca"
				escena.t = 0.0
				_decir(mu, ["¡Una canción para {pueblo}!", "¡Esta es nueva!", "¡Acérquense, acérquense!"][rng.randi() % 3], 2.6)
				# el público
				var pl: Vector2i = escena.plaza
				var puestos: Array = []
				for off in [Vector2i(-1, 2), Vector2i(1, 2), Vector2i(0, 2), Vector2i(-2, 1), Vector2i(2, 1)]:
					var q: Vector2i = pl + off
					if R._pisable(q.x, q.y) and not prohibidas.has(q):
						puestos.append(q)
				for id in libres:
					if escena.publico.size() >= mini(3, puestos.size()):
						break
					if not _disponible(id) or R.est[id].a == mu:
						continue
					var so: Dictionary = R.est[id]
					if (so.a.position - mu.position).length() / Main.T.x > 12.0:
						continue
					var w := {"a": so.a, "path": [], "vel": 36.0}
					if _ir(w, puestos[escena.publico.size()]):
						so.ocupado = true
						escena.publico.append({"s": so, "w": w})
		"toca":
			var t: float = escena.t
			mu.hop = absf(sin(t * 5.0)) * 2.0
			if fmod(t, 1.6) < dt * 1.01:
				mu.show_emote("♪", 1.2)
			if rng.randf() < dt * 3.0 and _en_vista(mu):
				var nota_col: Color = [Color("#ffe080"), Color("#a0d8ff"), Color("#ffa0c8")][rng.randi() % 3]
				m.fx.p_add(mu.position + Vector2(rng.randf_range(-8, 8), -50), Vector2(rng.randf_range(-10, 10), rng.randf_range(-24, -14)), 1.4, nota_col, 2.0, -6, "")
			for p in escena.publico:
				var so: Dictionary = p.s
				if _andar(p.w, dt) and so.a.path.is_empty():
					so.a.face_to(mu.position)
					so.a.hop = 1.5 if fmod(t * 2.0 + so.a.position.x, 1.0) < 0.25 else 0.0
					if rng.randf() < dt * 0.2:
						so.a.show_emote(["♪", "♥"][rng.randi() % 2], 1.2)
			if t > 26.0:
				mu.hop = 0.0
				_decir(mu, ["¡Gracias, gracias!", "¡Muchas gracias!", "¡Hasta la próxima!"][rng.randi() % 3], 2.4)
				for p in escena.publico:
					p.s.a.hop = 0.0
					p.s.a.show_emote("♥", 1.4)
				escena.fase = "fin"
				escena.t = 0.0
		"fin":
			if float(escena.t) > 2.5:
				_fin_escena()

func _paso_pesca(_dt: float) -> void:
	var s: Dictionary = escena.s
	var pe: Actor = s.a
	var t: float = escena.t
	match String(escena.fase):
		"pica":
			pe.hop = 2.0 if fmod(t * 6.0, 1.0) < 0.5 else 0.0
			if t > 2.2:
				pe.hop = 0.0
				var dv: Vector2 = Vector2(DIR.get(pe.view, Vector2i(0, 1)))
				var p: Vector2 = pe.position + dv * Main.T * 1.2
				for i in 10:
					m.fx.p_add(p + Vector2(rng.randf_range(-6, 6), -4), Vector2(rng.randf_range(-24, 24), rng.randf_range(-50, -20)), 0.6, Color(0.8, 0.95, 1.0, 0.9), 2.0, 160, "")
				_sfx(pe, "chorro", -12.0)
				if rng.randf() < 0.55:
					var k: String = ["burbujo", "escamin", "pipio"][rng.randi() % 3] if rng.randf() < 0.7 else _salvaje_del_lugar()
					var an := _actor_anima(k, p, "frente")
					an.hop = 10.0
					escena["an"] = an
					_decir(pe, ["¡Un %s! Vuelve al agua, amiguito." % _nombre_anima(k), "¡Mira, un %s! Lo suelto." % _nombre_anima(k)][rng.randi() % 2], 2.6)
				else:
					_decir(pe, ["…Era una bota vieja.", "…Otra vez algas.", "Se escapó. ¡Era enorme, te lo juro!"][rng.randi() % 3], 2.6)
				escena.fase = "fin"
				escena.t = 0.0
		"fin":
			var an = escena.get("an")
			if an != null and is_instance_valid(an):
				an.hop = maxf(0.0, 10.0 - t * 12.0)
				if t > 1.6 and an.visible:
					m.fx3.liberar(an)
					_soltar(an)
			if t > 3.0:
				_fin_escena()

func _fin_escena() -> void:
	if escena.is_empty():
		return
	var e := escena
	escena = {}
	var s: Dictionary = e.s
	s.ocupado = false
	s.wait = 1.0
	s.path = []
	s.step = null
	if is_instance_valid(s.a):
		s.a.hop = 0.0
	for p in e.get("publico", []):
		p.s.ocupado = false
		p.s.wait = rng.randf_range(0.5, 2.0)
		p.s.path = []
		p.s.step = null
		p.s.a.hop = 0.0
	var an = e.get("an")
	if an != null and is_instance_valid(an):
		if String(e.tipo) == "escapada" and not mascotas.has(String(s.g.id)):
			mascotas[String(s.g.id)] = {"a": an, "k": e.k, "t": 2.0}   # ahora la lleva consigo
		else:
			_soltar(an)
