class_name Jugar
extends Node
## Villa Musgo jugable (prueba 6): caminas con el joystick, hablas con la gente, entras al pasto alto
## y peleas de verdad: tú mueves a tu ánima, eliges cada ataque y esquivas.
## Los ataques de zona (rayo, meteoro, runa, tornado…) se esquivan saliendo de la marca a tiempo.

var m                         # main.gd
var ctl: Controles
var P: Actor
var comp: Actor               # tu ánima, que te sigue
var inicial := "tofu"
var estado := "mundo"         # mundo, dialogo, combate, trans
var activo := false           # hay combate en curso (main.gd le pasa los golpes)
var rng := RandomNumberGenerator.new()
var _rastro: Array = []       # posiciones recientes del jugador (para que el ánima lo siga)
var _paso := 0.0              # casillas caminadas dentro del pasto
var _gano_tomas := false
var _cerca: Dictionary = {}   # con qué se puede hablar ahora
var nivel_yo := 8             # nivel de tu ánima (sube con la EXP de los combates)
var exp_yo := 0
var mochila := {"pocion": 3, "superpocion": 1, "esfera": 5}
var dinero := 3000
var _menu: Menu = null
var tableros := {}            # especie -> nodos activos de su Constelación
var ataques := {}             # especie -> sus 4 ataques, si cambió alguno en la Constelación
var equipo: Array = []        # [{k, nivel, exp, hp}] el primero es el que te sigue y pelea
var _salvaje_ahora := false
var _atrapando := false
const MAX_EQUIPO := 6

func exp_necesaria() -> int:
	return nivel_yo * 12

const VEL_MUNDO := 3.4        # casillas por segundo
const PASTO := Rect2(16.0, 17.0, 4.2, 3.4)
const CENTRO_PASTO := Vector2(16.4, 18.9)
const CENTRO_PLAZA := Vector2(14.5, 10.8)

# ---------------------------------------------------------------- ataques
## nombre, tipo, potencia, recarga (s), forma (dist = a distancia, cerca = cuerpo a cuerpo,
## zona = marca en el suelo, propio = sobre sí mismo), golpe (s, solo para los de la prueba 5)
const MOV := {
	"zarpazo": ["Zarpazo", "normal", 40, 1.1, "cerca", 0.12],
	"carga": ["Carga Brutal", "normal", 70, 4.0, "dist", 0.0],
	"ascua": ["Ascua", "fuego", 45, 1.6, "dist", 0.57],
	"colmillo": ["Colmillo Ígneo", "fuego", 60, 3.0, "cerca", 0.15],
	"brasas": ["Lluvia de Brasas", "fuego", 50, 5.0, "zona", 0.0],
	"burbuja": ["Burbuja", "agua", 40, 1.5, "dist", 0.55],
	"chorro": ["Chorro", "agua", 55, 3.0, "dist", 0.5],
	"remolino": ["Remolino", "agua", 55, 5.5, "dist", 0.0],
	"ola": ["Gran Ola", "agua", 75, 7.0, "dist", 0.0],
	"hoja": ["Hoja Filo", "planta", 45, 2.2, "dist", 0.0],
	"raices": ["Látigo Cepa", "planta", 55, 4.0, "zona", 0.0],
	"rayo": ["Rayo", "electrico", 80, 5.0, "zona", 0.0],
	"cadena": ["Onda Estática", "electrico", 40, 1.8, "dist", 0.0],
	"terremoto": ["Terremoto", "roca", 70, 5.0, "dist", 0.0],
	"meteoro": ["Avalancha", "roca", 80, 6.0, "zona", 0.0],
	"coraza": ["Coraza", "roca", 0, 8.0, "propio", 0.0],
	"tornado": ["Tornado", "viento", 30, 6.0, "zona", 0.0],
	"enjambre": ["Zumbido", "bicho", 25, 3.0, "dist", 0.0],
	"sombra": ["Bola Sombra", "sombra", 70, 3.5, "dist", 0.0],
	"runa": ["Psicorrayo", "mente", 65, 4.0, "zona", 0.0],
	"aura": ["Anillo Ígneo", "fuego", 0, 8.0, "propio", 0.0],
	# los que se aprenden en la Constelación (usan efectos de los de arriba)
	"garra_umbria": ["Garra Umbría", "sombra", 70, 3.0, "cerca", 0.12],
	"lanzarrocas": ["Lanzarrocas", "roca", 50, 3.0, "zona", 0.0],
	"rocio": ["Rocío Sanador", "agua", 0, 9.0, "propio", 0.0],
	"acometida": ["Acometida", "normal", 45, 2.5, "dist", 0.0],
	"lanzallamas": ["Lanzallamas", "fuego", 80, 5.0, "dist", 0.75],
	"confusion": ["Confusión", "mente", 50, 3.5, "zona", 0.0],
	"rafaga": ["Ráfaga", "viento", 45, 4.0, "zona", 0.0],
}
## nombre del ataque en la Constelación -> ataque del combate (cuando ya existía con otro nombre)
const MOV_TABLERO := {"psicorrayo": "runa"}
## qué hace cada ataque (para la ficha y la Constelación)
const MOV_DESC := {"rocio": "Recupera el 25 % de sus PS."}
const TIPO_COL := {"normal": "#9c9484", "fuego": "#ee6a2c", "agua": "#4486e4", "planta": "#4eae44", "electrico": "#e0ac10",
	"roca": "#a4844c", "viento": "#62a8d0", "bicho": "#8eae20", "sombra": "#6a4ea4", "mente": "#e2508a"}
# eficacia: atacante -> defensor -> multiplicador (la misma tabla del juego, js/data.js)
const TABLA := {
	"normal": {"roca": 0.5},
	"fuego": {"planta": 2, "bicho": 2, "sombra": 2, "agua": 0.5, "roca": 0.5, "fuego": 0.5},
	"agua": {"fuego": 2, "roca": 2, "planta": 0.5, "agua": 0.5},
	"planta": {"agua": 2, "roca": 2, "fuego": 0.5, "planta": 0.5, "bicho": 0.5, "viento": 0.5},
	"electrico": {"agua": 2, "viento": 2, "planta": 0.5, "electrico": 0.5, "roca": 0.5},
	"roca": {"fuego": 2, "viento": 2, "bicho": 2, "electrico": 2, "roca": 0.5},
	"viento": {"planta": 2, "bicho": 2, "roca": 0.5, "electrico": 0.5},
	"bicho": {"planta": 2, "mente": 2, "fuego": 0.5, "viento": 0.5, "sombra": 0.5},
	"sombra": {"mente": 2, "sombra": 2, "normal": 0.5},
	"mente": {"bicho": 0.5, "mente": 0.5},
}
# ánimas: nombre, tipos, ataques
const ANIMA := {
	"tofu": ["Tofu", ["mente"], ["zarpazo", "runa", "carga", "tornado"]],
	"buppa": ["Buppa", ["roca"], ["carga", "terremoto", "meteoro", "coraza"]],
	"parker": ["Parker", ["sombra"], ["zarpazo", "sombra", "enjambre", "carga"]],
	"burbujo": ["Burbujo", ["agua"], ["burbuja", "chorro", "remolino", "ola"]],
	"ignito": ["Ignito", ["fuego"], ["ascua", "colmillo", "brasas", "aura"]],
	"rabin": ["Rabín", ["normal"], ["zarpazo", "carga"]],
	"pipio": ["Pipío", ["normal", "viento"], ["zarpazo", "tornado"]],
	"larvita": ["Larvita", ["bicho"], ["enjambre", "raices"]],
	"hongui": ["Hongui", ["planta"], ["hoja", "raices"]],
	"semillin": ["Semillín", ["planta"], ["hoja", "raices"]],
	"voltin": ["Voltín", ["electrico"], ["cadena", "rayo"]],
	"brisin": ["Brisín", ["viento"], ["tornado", "zarpazo"]],
	"guijin": ["Guijín", ["roca"], ["terremoto", "meteoro"]],
	"umbrin": ["Umbrín", ["sombra"], ["sombra", "zarpazo"]],
	"murcin": ["Murcín", ["sombra", "viento"], ["sombra", "tornado"]],
	"psiqui": ["Psiqui", ["mente"], ["runa", "zarpazo"]],
	"escamin": ["Escamín", ["agua"], ["burbuja", "remolino"]],
	"mistofa": ["Mistofa", ["mente"], ["zarpazo", "runa", "carga", "tornado"]],
	"buclon": ["Buclón", ["roca"], ["carga", "terremoto", "meteoro", "coraza"]],
	"gatumbra": ["Gatumbra", ["sombra"], ["zarpazo", "sombra", "enjambre", "carga"]],
}
## evoluciones de los iniciales: [en qué se convierte, nivel]. En el juego es al nivel 16;
## en esta prueba al 10, para poder verla sin jugar tanto.
const EVO := {"tofu": ["mistofa", 10], "buppa": ["buclon", 10], "parker": ["gatumbra", 10]}
const EVOLUCIONADAS := ["mistofa", "buclon", "gatumbra"]
const SALVAJES := ["rabin", "pipio", "larvita", "hongui", "semillin", "voltin", "brisin", "guijin", "umbrin", "murcin", "psiqui", "escamin"]

# ---------------------------------------------------------------- arranque
func _set_estado(e: String) -> void:
	if OS.get_environment("BOT") != "":
		print("jugar: ", estado, " -> ", e, "  t=%.1f" % (Time.get_ticks_msec() / 1000.0))
	estado = e

func empezar(main_node, ini: String) -> void:
	m = main_node
	inicial = ini
	equipo = [{"k": ini, "nivel": nivel_yo, "exp": 0, "hp": -1}]
	rng.randomize()
	P = m.A.player
	m._armar_obst()
	ctl = Controles.new()
	var capa := CanvasLayer.new()
	capa.layer = 20
	capa.add_child(ctl)
	m.add_child(capa)
	ctl.boton.connect(_boton)
	m.mundo.pasto_alto(PASTO)
	# todos en su sitio; el jugador sale de su casa
	P.at(Vector2(24.5, 20.6))
	P.face("frente")
	comp = m.actor("comp", "animas", inicial, Vector2(24.5, 21.3), "frente")
	m.atq = Ataques.new(m.fx3, m)
	m.cam_follow = P
	m.cam.position = P.position
	m.cam_to(P.position / Main.T)
	m.cam_follow = P
	m.cam_speed = 4.0
	m.mundo.dist = 20.0
	var cb3: Basis = m.mundo.cam3.global_transform.basis
	var piezas: Array = []
	m.atq.precalentar(m.mundo.cam3.global_position - cb3.z * 12.0, piezas)
	await m.fx3.precalentar()
	for pz in piezas:
		m.fx3._fin(pz)
	m.ui.title = {"t": 0.0, "dur": 4.0, "lines": ["VILLA MUSGO", "Prueba 6 · ahora juegas tú", "Mueve con el pulgar izquierdo · habla con la gente · el pasto alto tiene ánimas"]}
	_set_estado("mundo")
	if OS.get_environment("BOT") != "":
		_bot()

# ---------------------------------------------------------------- botones
func _boton(b: String) -> void:
	if (b == "a" or b == "b") and m.ui.dlg_on:
		m.ui.avanzar()
		return
	if b == "a":
		b = "hablar"
	if estado == "combate" and b == "atrapar" and activo and not _atrapando and _salvaje_ahora:
		_atrapar()
		return
	if estado == "mundo" and b == "menu":
		_abrir_menu()
	elif estado == "mundo" and b == "hablar" and not _cerca.is_empty():
		_hablar(_cerca)
	elif estado == "combate":
		if b == "esquivar":
			_esquivar(yo)
		elif b.begins_with("atq"):
			var i := int(b.substr(3))
			if i < yo.movs.size():
				_lanzar(yo, ri, i)

## guarda los datos del que pelea en su lugar del equipo
func guardar_lider() -> void:
	equipo[0] = {"k": inicial, "nivel": nivel_yo, "exp": exp_yo, "hp": _hp_yo}

## pone primero a otra ánima del equipo: ella te sigue y pelea
func poner_primero(i: int) -> void:
	if i <= 0 or i >= equipo.size():
		return
	guardar_lider()
	var e: Dictionary = equipo[i]
	equipo.remove_at(i)
	equipo.insert(0, e)
	inicial = e.k
	nivel_yo = e.nivel
	exp_yo = e.exp
	_hp_yo = e.hp
	comp.setup("animas", inicial)
	comp.play("reposo")
	comp.flash = 1.0

func _abrir_menu() -> void:
	_set_estado("menu")
	ctl.dir = Vector2.ZERO
	if P.action == "caminar":
		P.play("reposo")
	m.sfx("blip", -8.0)
	_menu = Menu.new()
	ctl.get_parent().add_child(_menu)
	_menu.abrir(self)
	await _menu.cerrado
	_menu = null
	_set_estado("mundo")

# ---------------------------------------------------------------- mundo
func _process(dt: float) -> void:
	if m == null:
		return
	match estado:
		"mundo":
			_caminar(dt)
		"combate":
			_combate(dt)
	_seguir(dt)
	if ctl:
		ctl.modo = "mundo" if estado == "mundo" else ("combate" if estado == "combate" and activo else "nada")
		if m.ui.dlg_on and ctl.modo != "combate":
			ctl.modo = "dialogo"

func _libre(p: Vector2) -> bool:
	for dx in [-0.22, 0.22]:
		var q := p + Vector2(dx, 0)
		var x := int(floor(q.x))
		var y := int(floor(q.y))
		if y < 0 or y >= m.L.rows.size() or x < 0 or x >= String(m.L.rows[y]).length():
			return false
		var ch := String(m.L.rows[y])[x]
		if not ch in ".:f":
			return false
		for o in m._obst:
			if q.x > o[1] and q.x < o[3] and q.y > o[2] and q.y < o[4]:
				return false
	return true

func _caminar(dt: float) -> void:
	var d := ctl.dir
	if d.length() > 0.05:
		var p := P.position / Main.T
		var corre: bool = ctl.corriendo
		var v := d * VEL_MUNDO * (1.7 if corre else 1.0) * dt
		var nx := p + Vector2(v.x, 0)
		var atascado := not _libre(p)
		if atascado or _libre(nx):
			p = nx
		var ny := p + Vector2(0, v.y)
		if atascado or _libre(ny):
			p = ny
		var antes := P.position / Main.T
		P.position = p * Main.T
		if PASTO.has_point(p):
			_paso += (p - antes).length()
			if _paso > 1.2:
				_paso = 0.0
				if rng.randf() < 0.3:
					_salvaje()
					return
		if absf(d.x) > absf(d.y):
			P.view = "lado" if d.x > 0 else "izq"
		else:
			P.view = "frente" if d.y > 0 else "espalda"
		var anim := "correr" if corre else "caminar"
		if P.action != anim:
			P.play(anim, false, 10.0)
		P.fps = (10.0 if corre else 7.0) + d.length() * 5.0
	elif P.action == "caminar" or P.action == "correr":
		P.play("reposo")
	_cerca = _que_hay_cerca()
	ctl.hablar_visible = not _cerca.is_empty()

var _comp_quieto := 0.0

func _seguir(dt: float) -> void:
	if estado == "combate" or comp == null:
		return
	# el rastro se guarda por distancia (no por cuadros): así sigue igual de cerca a 30 o a 60 FPS
	if _rastro.is_empty() or ((P.position - _rastro[-1]) / Main.T).length() > 0.08:
		_rastro.append(P.position)
		if _rastro.size() > 60:
			_rastro.pop_front()
	var meta: Vector2 = _rastro[0]
	var acum := 0.0
	for i in range(_rastro.size() - 1, 0, -1):
		acum += ((_rastro[i] - _rastro[i - 1]) / Main.T).length()
		if acum >= 1.0:
			meta = _rastro[i - 1]
			break
	# Antes se detenía y arrancaba varias veces por segundo (cada arranque volvía al primer cuadro
	# de la caminata y parecía deslizarse). Ahora avanza parejo y solo se para si lleva un rato quieta.
	var d := meta - comp.position
	var dl := d.length()
	var paso := 0.0
	if dl > 2.0:
		paso = minf(dl, (3.0 + (d / Main.T).length() * 2.0) * 32.0 * dt)
		comp.position = comp.position.move_toward(meta, paso)
	var vel := paso / maxf(dt, 0.001)
	if vel > 12.0:   # se decide por cuánto avanzó de verdad (al seguirte al mismo paso, la distancia es chica)
		_comp_quieto = 0.0
		if absf(d.x) > absf(d.y) * 1.6:
			comp.view = "lado" if d.x > 0 else "izq"
		else:
			comp.view = "frente" if d.y > 0 else "espalda"
		# si vas corriendo (B), también corre; con margen para no cambiar a cada rato
		var anim: String = comp.action if comp.action in ["caminar", "correr"] else "caminar"
		if vel > 165.0:
			anim = "correr"
		elif vel < 115.0:
			anim = "caminar"
		if comp.action != anim and not comp.once and (comp.action in ["reposo", "caminar", "correr"]):
			comp.play(anim, false, 10.0)
		if comp.action == "caminar" or comp.action == "correr":
			comp.fps = clampf(vel / (12.0 if anim == "correr" else 9.0), 7.0, 15.0)   # los pasos van al ritmo del avance
	else:
		_comp_quieto += dt
		if _comp_quieto > 0.25 and (comp.action == "caminar" or comp.action == "correr"):
			comp.play("reposo")

## gente y cosas con las que se puede hablar
func _que_hay_cerca() -> Dictionary:
	var p := P.position / Main.T
	for k in ["abuela", "nino", "chica", "tomas"]:
		var a: Actor = m.A[k]
		if not a.faded and p.distance_to(a.position / Main.T) < 1.4:
			return {"tipo": "persona", "k": k, "a": a}
	if p.distance_to(Vector2(19.2, 16.6)) < 1.6:
		return {"tipo": "pozo"}
	for b in m.L.buildings:
		var puerta := Vector2(b.x + b.door + 0.5, b.y + b.h + 0.3)
		if p.distance_to(puerta) < 1.0:
			return {"tipo": "puerta", "b": b.sprite}
	for c in [Vector2(17.5, 8.3), Vector2(17.5, 21.3)]:
		if p.distance_to(c) < 1.0:
			return {"tipo": "cartel"}
	return {}

const DICHOS := {
	"abuela": ["Abuela Rosa", ["¡Qué alegría verte! El pasto alto junto al pozo está lleno de ánimas salvajes.", "Si tu ánima se cansa, el agua del pozo la deja como nueva."]],
	"nino": ["Leo", ["¡Tomás dice que nadie le gana! Está frente al gimnasio.", "Dicen que los ataques con marca en el suelo se esquivan saliendo de la marca."]],
	"chica": ["Clara", ["¿Sabías que puedes esquivar justo antes del golpe? Si lo haces a tiempo, todo va más lento.", "Cada ataque tiene su recarga: mira el círculo blanco del botón."]],
}

func _hablar(c: Dictionary) -> void:
	_set_estado("dialogo")
	P.play("reposo")
	match c.tipo:
		"persona":
			var a: Actor = c.a
			a.face_to(P.position)
			P.face_to(a.position)
			if c.k == "tomas":
				if _gano_tomas:
					await m.ui.say("Tomás", "¡Qué combate! Tu %s es increíble. Hiedra te espera en el gimnasio." % ANIMA[inicial][0])
				else:
					await m.ui.say("Tomás", "¿Tú también tienes un ánima? ¡Mi Burbujo y yo te retamos!")
					await m.ui.close_dialog()
					await combate("burbujo", 8, CENTRO_PLAZA, a)
					return
			else:
				var d: Array = DICHOS[c.k]
				await m.ui.say(d[0], d[1][rng.randi() % d[1].size()])
		"pozo":
			await m.ui.say("", "Bebes agua fresca del pozo. %s recupera toda su energía." % ANIMA[inicial][0])
			comp.flash = 1.0
			m.fx3.liberar(comp)
			_hp_yo = -1
		"puerta":
			await m.ui.say("", "La puerta está cerrada. (Los interiores vienen en otra prueba.)")
		"cartel":
			await m.ui.say("", "VILLA MUSGO · «Donde crecen las primeras amistades».")
	await m.ui.close_dialog()
	_set_estado("mundo")

func _salvaje() -> void:
	var k: String = SALVAJES[rng.randi() % SALVAJES.size()]
	_salvaje_ahora = true
	await combate(k, rng.randi_range(4, 7), CENTRO_PASTO, null)   # vuelve al empezar la pelea

# ---------------------------------------------------------------- combate
var yo := {}
var ri := {}
var _hp_yo := -1              # vida que le queda a tu ánima entre combates (-1 = llena)
var _entrenador: Actor = null
var _rival_actor: Actor = null
var _cx := Vector2.ZERO       # centro del anillo (px)
const RX := 204.0   # arena algo más amplia (antes 170 × 62)
const RY := 74.0

## los 4 ataques de una especie (los de siempre, o los que eligió en la Constelación)
func movs_de(k: String) -> Array:
	if ataques.has(k):
		return ataques[k]
	return ANIMA[k][2] if ANIMA.has(k) else []

func _luchador(a: Actor, k: String, nivel: int, lado: String) -> Dictionary:
	var info: Array = ANIMA[k]
	var mx := 26 + nivel * 3
	var movs := []
	for mk in (movs_de(k) if lado == "izq" else info[2]):
		movs.append({"k": mk, "cd": 0.0})
	return {"a": a, "k": k, "nombre": info[0], "tipos": info[1], "nivel": nivel, "hp": mx, "max": mx,
		"movs": movs, "lado": lado, "busy": 0.0, "esq": 0.0, "invul": 0.0, "esq_cd": 0.0, "dv": Vector2.ZERO,
		"vel": Vector2.ZERO, "strafe": 1.0, "flip": 1.5, "pensar": 1.2, "def": 1.0, "atk": 1.0, "ult": "", "gh": 0.0, "caido": false}

## las estadísticas de la especie (las mismas del juego, datos/especies.json) cambian el daño:
## una especie de mucho Ataque o Especial pega más, una de mucha Defensa aguanta más
func _por_especie(f: Dictionary) -> void:
	var st := Menu.stats(f.k, 50)
	f.atk *= clampf((st.atk + st.esp) / 120.0, 0.75, 1.35)
	f.def *= clampf(st.def / 60.0, 0.75, 1.35)

func combate(k: String, nivel: int, centro: Vector2, entrenador: Actor) -> void:
	_set_estado("trans")
	_entrenador = entrenador
	m.sfx("reto", -5.0)
	P.show_emote("!")
	P.play("reposo")
	await m.wait(0.5)
	m.ui.flash(Color.WHITE, 0.8)
	m.ui.fade_a = 0.0
	var tw: Tween = m.create_tween()
	tw.tween_property(m.ui, "fade_a", 1.0, 0.25)
	await tw.finished
	# todos a sus puestos
	_cx = centro * Main.T
	m.arena_c = centro
	m.arena_visible = true
	P.at(centro + Vector2(-5.9, 0.1))
	P.face("lado")
	comp.at(centro + Vector2(-2.7, 0.2))
	comp.view = "lado"
	comp.appear = 0.0
	if entrenador:
		entrenador.at(centro + Vector2(5.9, 0.1))
		entrenador.face("izq")
	_rival_actor = m.actor("rival", "animas", k, centro + Vector2(2.7, 0.2), "izq")
	_rival_actor.appear = 0.0
	yo = _luchador(comp, inicial, nivel_yo, "izq")
	if _hp_yo > 0:
		yo.hp = _hp_yo
	yo.tal = Constelacion.talentos(inicial, tableros.get(inicial, []))
	yo.contra_t = 0.0
	yo.regen = 0.0
	if yo.tal.clave and yo.tal.tablero == "psiqui":   # Mente Serena: intimida al rival
		ri.atk *= 0.85
	var bo := Constelacion.bonos(inicial, tableros.get(inicial, []))
	yo.atk *= 1.0 + bo.atk + bo.esp
	yo.def *= 1.0 + bo.def
	ri = _luchador(_rival_actor, k, nivel, "der")
	_por_especie(yo)
	_por_especie(ri)
	ri.strafe = -1.0
	m.ign = comp
	m.bur = _rival_actor
	m.cam_fight = true
	m.cam_speed = 5.0
	m.mundo.dist = 21.0
	m.play_music("combate")
	tw = m.create_tween()
	tw.tween_property(m.ui, "fade_a", 0.0, 0.35)
	await m.wait(0.3)
	if entrenador:
		m.ui.show_big("¡Tomás te desafía!", Color("#ffd27a"), 1.3)
	else:
		m.ui.show_big("¡Un %s salvaje!" % ri.nombre, Color("#ffd27a"), 1.3)
	await m._release(_rival_actor)
	P.play("lanzar", true, 10.0)
	await m.wait(0.25)
	await m._release(comp)
	m.ui.set_hp("izq", yo.nombre.to_upper(), yo.nivel, yo.hp, yo.max, Color(TIPO_COL[yo.tipos[0]]))
	m.ui.set_hp("der", ri.nombre.to_upper(), ri.nivel, ri.hp, ri.max, Color(TIPO_COL[ri.tipos[0]]))
	m.create_tween().tween_property(m.ui, "hp_on", 1.0, 0.3)
	ctl.puede_atrapar = _salvaje_ahora and mochila.esfera > 0
	if OS.get_environment("BOT") != "":
		print("combate: salvaje=", _salvaje_ahora, " esferas=", mochila.esfera)
	ctl.ataques = []
	for mv in yo.movs:
		var d: Array = MOV[mv.k]
		ctl.ataques.append({"nombre": d[0], "col": Color(TIPO_COL[d[1]]), "cd": 0.0, "max": d[3]})
	m.ui.show_big("¡A pelear!", Color.WHITE, 0.9)
	activo = true
	_set_estado("combate")

func _combate(dt: float) -> void:
	for f in [yo, ri]:
		for mv in f.movs:
			mv.cd = maxf(0.0, mv.cd - dt)
		f.esq_cd = maxf(0.0, f.esq_cd - dt)
		f.invul = maxf(0.0, f.invul - dt)
	for i in yo.movs.size():
		ctl.ataques[i].cd = yo.movs[i].cd
	ctl.esquiva.cd = yo.esq_cd
	if not activo:
		return
	yo.contra_t = maxf(0.0, yo.contra_t - dt)
	if _tal(yo, "regen") > 0 and yo.hp < yo.max:
		yo.regen += yo.max * 0.006 * _tal(yo, "regen") * dt
		if yo.regen >= 1.0:
			yo.hp = mini(yo.max, yo.hp + int(yo.regen))
			yo.regen -= int(yo.regen)
			m.ui.hp[yo.lado].hp = float(yo.hp)
	# tu ánima: la mueves tú
	_mover(yo, ctl.dir * 165.0, dt)
	if _atrapando:
		return
	# el rival: busca su distancia, rodea, ataca y a veces esquiva
	var to: Vector2 = yo.a.position - ri.a.position
	var g := Vector2(to.x, to.y * 1.6)
	var dist := g.length()
	ri.flip -= dt
	if ri.flip <= 0.0:
		ri.flip = rng.randf_range(1.2, 2.6)
		ri.strafe = -ri.strafe
	var pref := 175.0
	var dirv := g / maxf(dist, 1.0)
	var want: Vector2 = dirv * clampf((dist - pref) * 2.0, -120.0, 120.0) + dirv.orthogonal() * ri.strafe * 70.0
	ri.vel = ri.vel.lerp(want, 1.0 - exp(-4.0 * dt))
	_mover(ri, ri.vel, dt)
	ri.pensar -= dt
	if ri.pensar <= 0.0 and ri.busy <= 0.0:
		var listos := []
		for i in ri.movs.size():
			if ri.movs[i].cd <= 0.0:
				listos.append(i)
		if listos.size() > 0:
			_lanzar(ri, yo, listos[rng.randi() % listos.size()])
			ri.pensar = rng.randf_range(1.3, 2.4)
		else:
			ri.pensar = 0.4

func _mover(f: Dictionary, v: Vector2, dt: float) -> void:
	var a: Actor = f.a
	if f.caido:
		return
	if f.esq > 0.0:
		f.esq -= dt
		a.position = _dentro(a.position + f.dv * dt)
		f.gh -= dt
		if f.gh <= 0.0:
			f.gh = 0.035
			m.fx.ghost(a, a.current_texture(), a.anchor, a.px_scale)
		return
	f.busy = maxf(0.0, f.busy - dt)
	var o: Dictionary = ri if f == yo else yo
	a.position = _dentro(a.position + v * Vector2(1, 0.62) * dt)
	if not a.once:
		a.view = "lado" if o.a.position.x > a.position.x else "izq"
		if v.length() > 25.0:
			if a.action != "correr":
				a.play("correr", false, 12.0)
		elif a.action != "reposo":
			a.play("reposo")

func _dentro(p: Vector2) -> Vector2:
	var e := (p - _cx) / Vector2(RX - 14, RY - 6)
	if e.length() > 1.0:
		return _cx + e.normalized() * Vector2(RX - 14, RY - 6)
	return p

func _esquivar(f: Dictionary) -> void:
	if f.esq_cd > 0.0 or f.caido:
		return
	var d: Vector2 = ctl.dir if f == yo else Vector2.ZERO
	if d.length() < 0.2:
		var o: Dictionary = ri if f == yo else yo
		var away: Vector2 = f.a.position - o.a.position
		d = Vector2(away.x, away.y * 1.6).normalized().orthogonal() * (1.0 if rng.randf() < 0.5 else -1.0)
	f.dv = Vector2(d.x, d.y * 0.62).normalized() * 330.0
	f.esq = 0.22
	f.invul = 0.32
	f.esq_cd = 1.0
	m.sfx("esquivar", -6.0)
	m.fx3.polvo(f.a, 4)

## Poses de ataque: los dibujos de PixelLab de «disparar» casi no se mueven, así que el ánima
## toma impulso (se agacha y se echa atrás), suelta el ataque estirándose hacia el rival y vuelve.
func _pose_impulso(s: Actor, forma: String) -> void:
	var dir := 1.0 if s.view == "lado" else -1.0
	var tw: Tween = m.create_tween().set_parallel()
	if forma == "propio":
		tw.tween_property(s, "estira", Vector2(1.18, 0.8), 0.1)
	else:
		tw.tween_property(s, "estira", Vector2(1.2, 0.78), 0.12).set_ease(Tween.EASE_OUT)   # se agacha
		tw.tween_property(s, "empuje", Vector2(-7.0 * dir, 0), 0.12)                        # y se echa atrás
	await tw.finished

func _pose_soltar(s: Actor, forma: String) -> void:
	var dir := 1.0 if s.view == "lado" else -1.0
	var tw: Tween = m.create_tween()
	if forma == "propio":   # se estira hacia arriba con un saltito
		tw.set_parallel()
		tw.tween_property(s, "estira", Vector2(0.86, 1.2), 0.08)
		tw.tween_property(s, "hop", 6.0, 0.08)
		tw.chain().tween_property(s, "hop", 0.0, 0.16)
		tw.parallel().tween_property(s, "estira", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		return
	var lejos := 14.0 if forma == "cerca" else 9.0
	tw.set_parallel()
	tw.tween_property(s, "estira", Vector2(1.24, 0.86), 0.06)   # se estira hacia adelante
	tw.tween_property(s, "empuje", Vector2(lejos * dir, 0), 0.06)
	tw.chain().tween_property(s, "empuje", Vector2(-2.0 * dir, 0), 0.12)   # retroceso del disparo
	tw.parallel().tween_property(s, "estira", Vector2(0.94, 1.06), 0.12)
	tw.chain().tween_property(s, "empuje", Vector2.ZERO, 0.18)
	tw.parallel().tween_property(s, "estira", Vector2.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _lanzar(f: Dictionary, o: Dictionary, i: int) -> void:
	if f.caido or o.caido or f.busy > 0.0 or f.esq > 0.0:
		return
	var mv: Dictionary = f.movs[i]
	if mv.cd > 0.0:
		return
	var d: Array = MOV[mv.k]
	mv.cd = d[3] * (1.0 - 0.06 * _tal(f, "celeridad"))
	f.ult = mv.k
	f.busy = 0.45
	var s: Actor = f.a
	var t: Actor = o.a
	s.view = "lado" if t.position.x > s.position.x else "izq"
	m.ui.banner(d[0], f.lado, Color(TIPO_COL[d[1]]))
	# a veces el rival intenta esquivar lo que le lanzas
	if f == yo and d[4] != "propio" and rng.randf() < 0.25:
		m.get_tree().create_timer(rng.randf_range(0.15, 0.35)).timeout.connect(func(): _esquivar(ri))
	if d[4] == "cerca":
		await _acercarse(f, o)
	await _pose_impulso(s, d[4])
	if f.caido or o.caido:
		return
	s.play("atacar" if d[4] == "cerca" else "disparar", true, 11.0)
	_pose_soltar(s, d[4])
	if d[4] == "dist":
		m.fx3.soplo(s, Color(TIPO_COL[d[1]]).lightened(0.3), d[1] == "agua")
	var fx3: Efectos3D = m.fx3
	var A: Ataques = m.atq
	match mv.k:
		"zarpazo":
			m.sfx("zarpazo", -5.0); fx3.zarpazo(s, t)
		"carga":
			m.sfx("golpe", -6.0); A.embestida(s, t)
		"ascua":
			m.sfx("fuego", -6.0); fx3.ascua(s, t, 0.42)
		"colmillo":
			m.sfx("fuego", -6.0); fx3.colmillo(s, t)
		"brasas":
			m.sfx("fuego", -6.0); A.lluvia_brasas(s, t)
		"burbuja":
			m.sfx("burbuja", -6.0); fx3.burbuja(s, t)
		"chorro":
			m.sfx("chorro", -6.0); fx3.chorro(s, t, 0.8)
		"remolino":
			m.sfx("chorro", -6.0); A.remolino(s, t)
		"ola":
			m.sfx("chorro", -4.0); A.ola(s, t)
		"hoja":
			m.sfx("lanzar", -6.0); A.hoja_filo(s, t)
		"raices":
			m.sfx("zarpazo", -6.0); A.raices(s, t)
		"rayo":
			m.sfx("alerta", -6.0); A.rayo(s, t)
		"cadena":
			m.sfx("alerta", -6.0); A.cadena(s, t)
		"terremoto":
			m.sfx("caer", -4.0); A.terremoto(s, t)
		"meteoro":
			m.sfx("caer", -5.0); A.meteoro(s, t)
		"coraza":
			m.sfx("caer", -6.0); A.escudo(s, 1.2); f.def = 1.6
			m.get_tree().create_timer(6.0).timeout.connect(func(): f.def = 1.0)
		"tornado":
			m.sfx("esquivar", -5.0); A.tornado(s, t)
		"enjambre":
			m.sfx("esquivar", -6.0); A.enjambre(s, t)
		"sombra":
			m.sfx("lanzar", -6.0); A.bola_sombra(s, t)
		"runa":
			m.sfx("aparece", -6.0); A.runa(s, t)
		"garra_umbria":
			m.sfx("zarpazo", -5.0); fx3.zarpazo(s, t)
		"lanzarrocas":
			m.sfx("caer", -5.0); A.meteoro(s, t)
		"rocio":
			m.sfx("burbuja", -5.0)
			fx3.polvo(s, 12, Color(0.6, 0.85, 1.0))
			fx3.onda(fx3.pies(s), Color(0.5, 0.8, 1.0), 0.3, 1.6, 0.6)
			fx3.glow(fx3.cuerpo(s), Color(0.7, 0.9, 1.0, 0.8), 1.2, 0.5, 1.8)
			var cura := int(ceil(f.max * 0.25))
			f.hp = mini(f.max, f.hp + cura)
			m.fx.pop_text(m.body(s) + Vector2(0, -30), "+%d PS" % cura, Color("#a8e8ff"))
		"acometida":
			m.sfx("golpe", -6.0); A.embestida(s, t)
		"lanzallamas":
			m.sfx("fuego", -5.0)
			for vez in 3:
				fx3.ascua(s, t, 0.4)
				await m.wait(0.12)
		"confusion":
			m.sfx("aparece", -6.0); A.runa(s, t)
		"rafaga":
			m.sfx("esquivar", -5.0); A.tornado(s, t)
		"aura":
			m.sfx("fuego", -6.0); fx3.aura(s, 1.2); f.atk = 1.4
			m.get_tree().create_timer(6.0).timeout.connect(func(): f.atk = 1.0)
	# los ataques de la prueba 5 no avisan cuándo golpean: se agenda el golpe
	if d[5] > 0.0:
		await m.wait(d[5])
		golpe(s, t)

## los ataques cuerpo a cuerpo corren hasta el rival si está lejos
func _acercarse(f: Dictionary, o: Dictionary) -> void:
	var a: Actor = f.a
	var t := 0.0
	a.play("correr", false, 18.0)
	while t < 0.35:
		var d: Vector2 = o.a.position - a.position
		if absf(d.x) < 44.0 and absf(d.y) < 14.0:
			break
		var meta: Vector2 = o.a.position + Vector2(-38.0 if d.x > 0 else 38.0, 0)
		a.position = _dentro(a.position.move_toward(meta, 520.0 * get_process_delta_time()))
		t += get_process_delta_time()
		await m.get_tree().process_frame

## main.gd pasa aquí los golpes de los ataques
func _tal(f: Dictionary, k: String) -> int:
	return int(f.get("tal", {}).get(k, 0))

func golpe(src: Actor, dst: Actor) -> void:
	if not activo:
		return
	var f: Dictionary = yo if src == yo.a else ri
	var o: Dictionary = ri if f == yo else yo
	if dst != o.a or o.caido:
		return
	if o.invul > 0.0:
		var perfecta: bool = o.esq > 0.12
		m.fx.pop_text(m.body(dst) + Vector2(0, -30), "¡Esquiva perfecta!" if perfecta else "¡Esquivó!", Color("#c8ecff"), perfecta)
		if perfecta and o == yo and _tal(yo, "contra") > 0:
			yo.contra_t = 3.0
		if perfecta and o == yo:
			Engine.time_scale = 0.3 * Main.VEL
			m.get_tree().create_timer(0.25, true, false, true).timeout.connect(func(): Engine.time_scale = Main.VEL)
		return
	var d: Array = MOV.get(f.ult, MOV.zarpazo)
	var ef := 1.0
	for tp in o.tipos:
		ef *= float(TABLA.get(d[1], {}).get(tp, 1.0))
	# talentos y nodo clave de la Constelación (solo tu ánima los tiene)
	var extra := 1.0
	var cerca: bool = d[4] == "cerca"
	extra *= 1.0 + 0.06 * _tal(f, "fuerza" if cerca else "punteria")
	if f == yo and yo.contra_t > 0.0:
		extra *= 1.0 + 0.15 * _tal(yo, "contra")
	if f == yo and yo.tal.get("clave", false) and yo.tal.tablero == "umbrin" and d[1] == "sombra":
		extra *= 1.15
	if o == yo:
		extra *= 1.0 - 0.05 * _tal(yo, "piel")
		if yo.tal.get("clave", false) and yo.tal.tablero == "guijin" and ef > 1.0:
			extra *= 0.8
	var critico := rng.randf() < 0.08 + 0.05 * _tal(f, "ferocidad")
	var dmg := int(round(d[2] * 0.2 * f.atk / o.def * ef * extra * rng.randf_range(0.85, 1.0) * (1.5 if critico else 1.0))) + 1
	if f == yo and cerca and _tal(yo, "furia") > 0:
		for mv2 in yo.movs:
			mv2.cd = maxf(0.0, mv2.cd - 0.2 * _tal(yo, "furia"))
	o.hp = maxi(0, o.hp - dmg)
	m.ui.damage(o.lado, dmg)
	dst.flash = 1.0
	if not dst.once or dst.action == "golpe":
		dst.play("golpe", true, 6.0)
	var dir := 1.0 if dst.position.x > src.position.x else -1.0
	o.vel = Vector2(dir * 160.0, 0)
	dst.position = _dentro(dst.position + Vector2(dir * 10.0, 0))
	m.shake = maxf(m.shake, 5.0 if dmg < 10 else 9.0)
	m.fx.pop_text(m.body(dst) + Vector2(0, -22), str(dmg), Color("#ffd040") if critico or ef > 1.0 else Color("#fff4f0"), critico)
	if ef > 1.0:
		m.fx.pop_text(m.body(dst) + Vector2(0, -44), "¡Muy eficaz!", Color("#ffb050"))
	elif ef < 1.0:
		m.fx.pop_text(m.body(dst) + Vector2(0, -44), "Poco eficaz…", Color("#b0b8c8"))
	m.sfx("golpe", -5.0)
	if o.hp <= 0:
		_fin(f, o)

func golpe_zona(src: Actor, dst: Actor, c: Vector3, r: float) -> bool:
	var q: Vector3 = m.fx3.pies(dst)
	if Vector2(q.x - c.x, q.z - c.z).length() <= r:
		golpe(src, dst)
		return true
	if activo and dst == yo.a:
		m.fx.pop_text(m.body(dst) + Vector2(0, -30), "¡Fuera de la marca!", Color("#c8ecff"))
	return false

## Lanzas una esfera: el ánima salvaje entra, la esfera se sacude y, con suerte, se queda.
## Mientras más débil esté, más fácil es atraparla.
func _atrapar() -> void:
	if mochila.esfera <= 0:
		return
	_atrapando = true
	if OS.get_environment("BOT") != "":
		print("atrapar: lanzo esfera, PS del rival ", ri.hp, "/", ri.max)
	mochila.esfera -= 1
	ctl.puede_atrapar = mochila.esfera > 0
	var prob := clampf(1.0 - float(ri.hp) / ri.max * 0.85, 0.15, 0.95)
	var rival: Actor = ri.a
	ri.busy = 99.0
	P.play("disparar" if not P.frames("disparar", P.view).is_empty() else "reposo")
	m.sfx("lanzar", -5.0)
	var a3: Vector3 = m.fx3.pies(P) + Vector3(0, 1.0, 0)
	var b3: Vector3 = m.fx3.pies(rival) + Vector3(0, 0.6, 0)
	var esfera = m.fx3._bill("fx_glow", Color(1, 0.35, 0.3, 1), 0.7)
	m.fx3.add_child(esfera)
	var t := 0.0
	while t < 0.5:
		t += get_process_delta_time()
		var k := clampf(t / 0.5, 0.0, 1.0)
		esfera.position = a3.lerp(b3, k) + Vector3(0, sin(k * PI) * 1.6, 0)
		await m.get_tree().process_frame
	m.fx3.glow(b3, Color(1, 0.4, 0.35, 1), 1.2, 0.2, 1.6)
	m.sfx("aparece", -5.0)
	var tw: Tween = m.create_tween()
	tw.tween_property(rival, "appear", 0.0, 0.25)
	esfera.position = m.fx3.pies(rival) + Vector3(0, 0.3, 0)
	var ok := true
	for i in 3:
		await m.wait(0.55)
		var tw2: Tween = m.create_tween()
		tw2.tween_property(esfera, "position:x", esfera.position.x + 0.15, 0.08)
		tw2.tween_property(esfera, "position:x", esfera.position.x - 0.15, 0.12)
		tw2.tween_property(esfera, "position:x", esfera.position.x, 0.08)
		m.sfx("blip", -8.0)
		if rng.randf() > pow(prob, 1.0 / 3.0):
			ok = false
			break
	if OS.get_environment("BOT") != "":
		print("atrapar: prob %.2f -> %s" % [prob, ok])
	if not ok:
		m.fx3._fin(esfera)
		m.fx3.glow(m.fx3.pies(rival) + Vector3(0, 0.6, 0), Color(1, 1, 1, 1), 1.0, 0.15, 1.4)
		var tw3: Tween = m.create_tween()
		tw3.tween_property(rival, "appear", 1.0, 0.2)
		m.ui.show_big("¡Se escapó!", Color("#ffb0a0"), 1.0)
		ri.busy = 0.3
		_atrapando = false
		P.play("reposo")
		return
	# ¡atrapada!
	activo = false
	m.fx3.glow(esfera.position, Color(1, 0.95, 0.6, 1), 1.0, 0.3, 1.6)
	m.fx3._fin(esfera)
	m.play_music("victoria")
	m.create_tween().tween_property(m.ui, "hp_on", 0.0, 0.3)
	var nombre: String = ri.nombre
	if equipo.size() < MAX_EQUIPO:
		equipo.append({"k": ri.k, "nivel": ri.nivel, "exp": 0, "hp": -1})
		m.ui.show_big("¡Atrapaste a %s!" % nombre, Color("#ffe080"), 2.0)
	else:
		m.ui.show_big("¡Atrapaste a %s! (equipo lleno: se fue a la caja)" % nombre, Color("#ffe080"), 2.0)
	P.face("frente")
	P.play("animar", false, 4.0)
	m._hops(comp, 3, 16.0)
	_hp_yo = yo.hp
	await m.wait(2.4)
	P.play("reposo")
	_atrapando = false
	ri.caido = true
	await _volver(yo, ri)
	_set_estado("dialogo")
	await m.ui.say("", "%s se une a tu equipo. En el menú (Equipo) puedes ponerla primera para que pelee." % nombre)
	await m.ui.close_dialog()
	_set_estado("mundo")

func _fin(gana: Dictionary, pierde: Dictionary) -> void:
	activo = false
	pierde.caido = true
	if OS.get_environment("BOT") != "":
		print("combate: gana ", gana.nombre, " (", gana.hp, "/", gana.max, ")")
	Engine.time_scale = 0.35 * Main.VEL
	m.get_tree().create_timer(0.5, true, false, true).timeout.connect(func(): Engine.time_scale = Main.VEL)
	await m.wait(0.3)
	pierde.a.play("caer", true, 7.0)
	m.sfx("caer", -5.0)
	await m.wait(1.0)
	m.create_tween().tween_property(m.ui, "hp_on", 0.0, 0.3)
	if gana == yo:
		m.play_music("victoria")
		m.ui.show_big("¡VICTORIA!", Color("#a8f080"), 1.8)
		m.fx.pop_text(m.body(comp) + Vector2(0, -36), "+%d EXP" % (pierde.nivel * 9), Color("#a8f080"))
		var tw: Tween = m.create_tween()
		tw.tween_property(pierde.a, "appear", 0.0, 0.4)
		P.face("frente")
		P.play("animar", false, 4.0)
		m._hops(comp, 3, 16.0)
		_hp_yo = yo.hp
		await m.wait(2.2)
		P.play("reposo")
		exp_yo += pierde.nivel * 9
		while exp_yo >= exp_necesaria():
			exp_yo -= exp_necesaria()
			nivel_yo += 1
			_hp_yo = mini(26 + nivel_yo * 3, yo.hp + 3) if _hp_yo > 0 else -1
			m.sfx("aparece", -5.0)
			m.ui.show_big("¡%s sube al nivel %d!" % [yo.nombre, nivel_yo], Color("#ffe080"), 1.8)
			comp.flash = 1.0
			await m.wait(1.9)
		await _evolucionar()
	else:
		m.ui.show_big("%s no puede más…" % yo.nombre, Color("#ffb0a0"), 1.8)
		await m.wait(2.0)
		_hp_yo = -1
	await _volver(gana, pierde)
	if _entrenador and gana == yo:
		_gano_tomas = true
		_set_estado("dialogo")
		await m.ui.say("Tomás", "¡Qué combate! Tu %s es increíble. ¡Hiedra te espera en el gimnasio!" % ANIMA[inicial][0])
		await m.ui.close_dialog()
	elif gana != yo:
		_set_estado("dialogo")
		await m.ui.say("", "Corres al pozo con %s. Después de un poco de agua fresca, vuelve a estar lista." % yo.nombre)
		await m.ui.close_dialog()
	_entrenador = null
	_set_estado("mundo")

## Escena de evolución: el ánima brilla, alterna entre su forma vieja y la nueva cada vez más
## rápido y aparece convertida.
func _evolucionar() -> void:
	var e: Array = EVO.get(inicial, [])
	if e.is_empty() or nivel_yo < e[1]:
		return
	var viejo: String = inicial
	var nuevo: String = e[0]
	var nv: String = ANIMA[viejo][0]
	var nn: String = ANIMA[nuevo][0]
	comp.view = "frente"
	comp.play("reposo")
	m.ui.show_big("¿Eh? ¡%s está evolucionando!" % nv, Color.WHITE, 2.2)
	m.sfx("alerta", -6.0)
	await m.wait(1.6)
	for i in 14:
		var intervalo := lerpf(0.4, 0.05, float(i) / 13.0)
		comp.setup("animas", nuevo if i % 2 == 0 else viejo)
		comp.play("reposo")
		comp.flash = 0.85
		if i % 3 == 0:
			m.fx3.liberar(comp)
		await m.wait(intervalo)
	comp.setup("animas", nuevo)
	comp.play("reposo")
	m.ui.flash(Color.WHITE, 0.9)
	m.fx3.liberar(comp)
	m.fx3.glow(m.fx3.cuerpo(comp, 14), Color(1, 0.95, 0.7, 1), 3.0, 0.6, 2.5)
	m.shake = 8.0
	m.sfx("aparece", -4.0)
	comp.flash = 1.0
	m.play_music("victoria")
	tableros[nuevo] = tableros.get(viejo, [])
	if ataques.has(viejo):
		ataques[nuevo] = ataques[viejo]
	inicial = nuevo
	if yo:
		yo.nombre = nn
		yo.k = nuevo
	await m.wait(0.6)
	m.ui.show_big("¡%s evolucionó en %s!" % [nv, nn], Color("#ffe080"), 2.6)
	m._hops(comp, 2, 18.0)
	await m.wait(2.8)

## vuelta al pueblo después del combate
func _volver(gana: Dictionary, pierde: Dictionary) -> void:
	m.cam_fight = false
	m.arena_visible = false
	var tw2: Tween = m.create_tween()
	tw2.tween_property(m.ui, "fade_a", 1.0, 0.3)
	await tw2.finished
	pierde.a.faded = true
	yo.caido = false
	if _rival_actor:
		_rival_actor.faded = true
	comp.appear = 1.0
	comp.faded = false
	comp.play("reposo")
	if gana != yo:
		P.at(Vector2(18.0, 16.9))   # despiertas junto al pozo
		P.face("frente")
	comp.position = P.position + Vector2(0, 18)
	_rastro.clear()
	m.cam_follow = P
	m.cam_speed = 4.0
	m.mundo.dist = 20.0
	m.play_music("pueblo")
	_salvaje_ahora = false
	ctl.puede_atrapar = false
	var tw3: Tween = m.create_tween()
	tw3.tween_property(m.ui, "fade_a", 0.0, 0.4)
	await tw3.finished

# ---------------------------------------------------------------- jugador automático
## Para grabar el video y probar sin celular: camina, habla, pelea con Tomás, entra al pasto y
## pelea con un ánima salvaje. Usa los mismos botones que el jugador.
func _ir(dest: Vector2, tope := 8.0) -> void:
	ctl.bot = true
	var t := 0.0
	while t < tope:
		var p := P.position / Main.T
		var d := dest - p
		if d.length() < 0.25:
			break
		ctl.dir = d.normalized()
		t += get_process_delta_time()
		await m.get_tree().process_frame
	ctl.dir = Vector2.ZERO
	print("bot: llegó a ", P.position / Main.T, " (quería ", dest, ") estado ", estado)

func _esperar_estado(e: String) -> void:
	while estado != e:
		await m.get_tree().process_frame

func _pelear_bot() -> void:
	ctl.bot = true
	var orden := [0, 1, 0, 2, 0, 3, 1, 0]
	var n := 0
	var t := 0.0
	while estado == "combate" or estado == "trans":
		await m.get_tree().process_frame
		if estado != "combate" or not activo:
			continue
		t += get_process_delta_time()
		# se mueve en círculos alrededor del rival
		var to: Vector2 = ri.a.position - yo.a.position
		ctl.dir = Vector2(to.x, to.y * 1.6).normalized().orthogonal() * 0.8 + Vector2(to.x, 0).normalized() * (0.4 if absf(to.x) > 170 else -0.4)
		if ctl.puede_atrapar and not _atrapando and ri.hp < ri.max * 0.6:
			_boton("atrapar")
		if _atrapando:
			continue
		# esquiva cuando el rival acaba de lanzar algo
		if ri.busy > 0.4 and yo.esq_cd <= 0.0 and rng.randf() < 0.5:
			_boton("esquivar")
		if t > 0.9:
			t = 0.0
			var i: int = orden[n % orden.size()]
			if i < yo.movs.size() and yo.movs[i].cd <= 0.0:
				_boton("atq%d" % i)
				n += 1
			else:
				for j in yo.movs.size():
					if yo.movs[j].cd <= 0.0:
						_boton("atq%d" % j)
						break
	ctl.dir = Vector2.ZERO

func _bot() -> void:
	await m.wait(3.0)
	if OS.get_environment("BOT") == "1":
		# activa todos los nodos de la primera etapa de la Constelación (prueba los talentos en combate)
		var tab := Constelacion.tablero(inicial)
		var own: Array = [tab.start.id]
		for n in tab.nodes:
			if n.stage == 1 and n.ch != "L" and not n.id in own:
				own.append(n.id)
		tableros[inicial] = own
		print("bot: talentos ", Constelacion.talentos(inicial, own))
	if OS.get_environment("BOT") == "evo":   # solo la escena de evolución (video)
		await m.wait(1.0)
		_set_estado("dialogo")
		nivel_yo = 10
		m.cam_follow = comp
		m.mundo.dist = 15.0
		await _evolucionar()
		m.mundo.dist = 20.0
		m.cam_follow = P
		_set_estado("mundo")
		m.play_music("pueblo")
		_abrir_menu()
		await m.wait(2.5)
		_menu._cerrar()
		await m.wait(0.8)
		print("evo: ahora es ", inicial)
		m.get_tree().quit()
		return
	if OS.get_environment("BOT") == "constel":   # solo revisa la Constelación (capturas)
		nivel_yo = 14
		_abrir_menu()
		await m.wait(1.0)
		_menu.abrir_constelacion()
		await m.wait(1.5)
		var c: Constelacion = _menu._const
		for vez in 4:
			for n in c.B.nodes:
				if c._estado(n) == "ok":
					c.elegir(n.id)
					break
			await m.wait(1.0)
			c.activar_elegido()
			await m.wait(1.0)
		for n in c.B.nodes:
			if c._estado(n) == "etapa":
				c.elegir(n.id)
				break
		await m.wait(1.5)
		for n in c.B.nodes:
			if n.ch == "K":
				c.elegir(n.id)
		await m.wait(1.5)
		# un nodo de ataque: la demostración chica, en grande y la ventanita para aprenderlo
		c._aprende = ""
		for n in c.B.nodes:
			if n.ch == "M":
				c.elegir(n.id)
				break
		await m.wait(2.0)
		c._grande = true
		await m.wait(2.5)
		c._grande = false
		c._aprende = c._clave(c.B.nodes[c.sel])
		await m.wait(1.5)
		c._olvidar(3)
		await m.wait(1.5)
		print("constel: ataques ", movs_de(inicial))
		print("constel: bonos ", Constelacion.bonos(inicial, tableros[inicial]))
		m.get_tree().quit()
		return
	if OS.get_environment("BOT") == "ataque":   # un combate corto para ver poses y tamaños (video)
		var rv := OS.get_environment("RIVAL")
		_salvaje_ahora = true
		combate(rv if rv != "" else "burbujo", 6, CENTRO_PASTO, null)
		await _esperar_estado("combate")
		var fin := Time.get_ticks_msec() + 16000
		ctl.bot = true
		var n := 0
		while estado == "combate" and n < 10:
			_lanzar(ri, yo, 0)   # el rival usa su primer ataque (Burbujo: Burbuja)
			await m.wait(1.0)
			_boton("atq%d" % (n % 4))
			n += 1
			await m.wait(1.0)
		m.get_tree().quit()
		return
	if OS.get_environment("BOT") == "paseo":   # caminar, correr y un diálogo con A y B (video)
		ctl.bot = true
		for paso in [[Vector2(-1, 0), 1.0, false], [Vector2(-1, 0), 1.0, false], [Vector2(1, 0), 0.8, true], [Vector2(1, 0), 0.6, true], [Vector2.ZERO, 1.2, false]]:
			ctl.dir = paso[0]
			ctl.correr_bot = paso[2]
			await m.wait(paso[1])
			print("paseo: ", P.action, " / ánima ", comp.action, " fps ", snappedf(comp.fps, 0.1))
		_set_estado("dialogo")
		var t0 := Engine.get_process_frames()
		var listo := [false]
		var hablar := func():
			await m.ui.say("Tomás", "¿Tú también tienes un ánima? ¡Mi Burbujo y yo te retamos! Prepárate, que no te la vamos a dejar fácil.")
			listo[0] = true
		hablar.call()
		await m.wait(0.5)
		_boton("a")   # muestra el texto entero
		await m.wait(0.8)
		_boton("b")   # pasa al siguiente
		while not listo[0]:
			await m.get_tree().process_frame
		print("paseo: diálogo pasado en ", int((Engine.get_process_frames() - t0) / 30.0 * 1000), " ms de juego (sin apretar: ~", int((1.3 + 103 * 0.018 + 103 / 38.0) * 1000), ")")
		await m.ui.close_dialog()
		_set_estado("mundo")
		await m.wait(1.0)
		m.get_tree().quit()
		return
	if OS.get_environment("BOT") == "clicconst":   # toques reales en la Constelación
		nivel_yo = 14
		_abrir_menu()
		await m.wait(1.0)
		_menu.abrir_constelacion()
		await m.wait(1.0)
		var c: Constelacion = _menu._const
		var meta := -1
		for n in c.B.nodes:
			if c._estado(n) == "ok":
				meta = n.id
				break
		var pt: Vector2 = c._pos(c.B.nodes[meta]) * Menu.S
		for vez in 2:
			for down in [true, false]:
				var ev := InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_LEFT
				ev.pressed = down
				ev.position = pt
				ev.global_position = pt
				Input.parse_input_event(ev)
				await m.wait(0.1)
			await m.wait(0.4)
			print("clicconst: toque ", vez + 1, " sel=", c.sel, " meta=", meta, " estado=", c._estado(c.B.nodes[meta]))
		m.get_tree().quit()
		return
	if OS.get_environment("BOT") == "clic":   # prueba de clics de verdad sobre el menú
		_abrir_menu()
		await m.wait(1.0)
		for pt in [Vector2(1665, 351), Vector2(1100, 260), Vector2(1700, 1010), Vector2(1665, 275), Vector2(1200, 260), Vector2(1500, 280)]:
			for down in [true, false]:
				var ev := InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_LEFT
				ev.pressed = down
				ev.position = pt
				ev.global_position = pt
				Input.parse_input_event(ev)
				await m.wait(0.1)
			await m.wait(0.5)
			print("clic: ", pt, " -> pantalla ", _menu.pant, " bolsillo ", _menu._bolsillo, " popup ", _menu._popup.size(), " sel ", _menu._sel)
			print("menu rect ", _menu.get_global_rect(), " vis ", _menu.is_visible_in_tree(), " ventana ", m.get_window().size, " hover ", m.get_viewport().gui_get_hovered_control())
		m.get_tree().quit()
		return
	if OS.get_environment("BOT") == "menu":   # recorre los menús (capturas)
		_hp_yo = 31
		equipo.append({"k": "burbujo", "nivel": 6, "exp": 20, "hp": 12})
		equipo.append({"k": "pipio", "nivel": 5, "exp": 0, "hp": -1})
		_abrir_menu()
		await m.wait(1.5)
		_menu._mostrar("mochila")
		await m.wait(1.0)
		_menu._tocar_objeto(0)
		await m.wait(1.0)
		_menu._elegir_anima("pocion")
		await m.wait(1.0)
		_menu._usar_en("pocion", 1)
		await m.wait(1.0)
		_menu._bolsillo = 1
		await m.wait(1.0)
		_menu._mostrar("equipo")
		await m.wait(1.0)
		_menu._tocar_anima(1)
		await m.wait(1.0)
		_menu._popup = []
		_menu._sel = 0
		_menu._mostrar("ficha")
		for p in 3:
			_menu._pag = p
			_menu._mov = 1
			await m.wait(1.0)
		_menu._mostrar("tarjeta")
		await m.wait(1.0)
		_menu._mostrar("pausa")
		await m.wait(1.0)
		m.get_tree().quit()
		return
	await _ir(Vector2(24.5, 21.35))
	await _ir(Vector2(15.0, 21.35))
	await _ir(Vector2(15.0, 13.5))
	await _ir(Vector2(17.1, 13.5))
	await _ir(Vector2(17.1, 10.4))
	_boton("hablar")
	await _esperar_estado("combate")
	await _pelear_bot()
	await _esperar_estado("mundo")
	await m.wait(0.5)
	# primero al pozo, a curarse
	await _ir(Vector2(17.1, 13.5))
	await _ir(Vector2(17.1, 16.9))
	await _ir(Vector2(18.0, 16.9))
	_boton("hablar")
	await m.wait(0.3)
	await _esperar_estado("mundo")
	await _ir(Vector2(17.1, 16.9))
	await _ir(Vector2(15.0, 16.9))
	await _ir(Vector2(15.0, 18.4))
	# pasea por el pasto hasta que salga un ánima
	var k := 0
	while estado == "mundo" and k < 20:
		await _ir(Vector2(16.4, 18.0) if k % 2 == 0 else Vector2(19.6, 19.6), 3.0)
		k += 1
	await _esperar_estado("combate")
	await _pelear_bot()
	await _esperar_estado("mundo")
	await m.wait(0.5)
	if equipo.size() > 1:
		# revisa el equipo y pone primera a la nueva
		_abrir_menu()
		await m.wait(1.5)
		_menu._sel = 1
		_menu._mostrar("equipo")
		await m.wait(2.0)
		poner_primero(1)
		_menu._sel = 0
		_menu._mostrar("equipo")
		await m.wait(2.0)
		_menu._cerrar()
		await _esperar_estado("mundo")
		print("bot: ahora pelea ", inicial)
		await _ir(Vector2(15.0, 18.4))
	await _ir(Vector2(17.1, 16.9))
	await _ir(Vector2(18.0, 16.9))
	_boton("hablar")
	await m.wait(4.0)
	await _esperar_estado("mundo")
	await m.wait(1.0)
	if m.medidor:
		m.medidor.mostrar_resumen()
	if OS.get_environment("SALTAR") == "jugar":
		m.get_tree().quit()
