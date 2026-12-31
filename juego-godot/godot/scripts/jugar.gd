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
var flags := {}               # lo que ya pasó: tomas, medalla_raiz, entrenadores vencidos, objetos recogidos
var _gano_tomas: bool:
	get:
		return flags.get("tomas", false)
var mapa := "villa"
var _guardar_t := 0.0         # guardado automático mientras caminas
var _objetos := {}            # flag -> brillo en el suelo de un objeto por recoger
var _cola: Array = []         # ánimas que le quedan al entrenador en este combate
var _g_rival: Dictionary = {} # el entrenador (sus datos del mapa) con quien peleas
var _hablando := 0
var _pos_antes: Array = []    # dónde estaban tú y el entrenador antes del combate            # para alternar lo que dice cada persona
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
const NOMBRE_MAPA := {"villa": "Villa Musgo", "ruta1": "Ruta 1", "gimnasio": "Gimnasio Musgo"}
const OBJETO_NOMBRE := {"esfera": "Esfera", "pocion": "Poción", "superpocion": "Superpoción"}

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
	"esporas": ["Esporas", "planta", 45, 5.0, "zona", 0.0],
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
	"hongui": ["Hongui", ["planta"], ["hoja", "esporas"]],
	"semillin": ["Semillín", ["planta"], ["hoja", "raices"]],
	"hojardo": ["Hojardo", ["planta"], ["hoja", "raices", "esporas", "zarpazo"]],
	"crisalix": ["Crisálix", ["bicho"], ["enjambre", "coraza"]],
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
## (antes, en la prueba, al 10).
const EVO := {"tofu": ["mistofa", 16], "buppa": ["buclon", 16], "parker": ["gatumbra", 16]}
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
	mapa = m.L.get("id", "villa")
	var guardada := {}
	if Config.continuar or Config.llegada != null:
		guardada = Partida.cargar()
	if not guardada.is_empty():
		_aplicar(guardada)
	else:
		Partida.borrar()   # partida nueva
	P = m.A.player
	m._armar_obst()
	ctl = Controles.new()
	var capa := CanvasLayer.new()
	capa.layer = 20
	capa.add_child(ctl)
	m.add_child(capa)
	ctl.boton.connect(_boton)
	for r in m.L.get("pasto", []):
		m.mundo.pasto_alto(Rect2(r[0], r[1], r[2], r[3]))
	# dónde aparece: al cambiar de mapa, en la entrada; al continuar, donde guardó; si no, al inicio
	var donde: Array = m.L.get("inicio", [24.5, 20.6, "frente"])
	if Config.llegada != null:
		donde = Config.llegada
	elif not guardada.is_empty() and guardada.get("mapa", "") == mapa and guardada.has("pos"):
		donde = guardada.pos
	Config.llegada = null
	Config.continuar = false
	P.at(Vector2(donde[0], donde[1]))
	P.face(donde[2] if donde.size() > 2 else "frente")
	var atras := {"frente": Vector2(0, -0.7), "espalda": Vector2(0, 0.7), "lado": Vector2(-0.7, 0), "izq": Vector2(0.7, 0)}
	comp = m.actor("comp", "animas", inicial, Vector2(donde[0], donde[1]) + atras.get(P.view, Vector2(0, 0.7)), P.view)
	_armar_gente()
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
	var lema := {"villa": "Mueve con el pulgar izquierdo · A habla · B corre · el pasto alto tiene ánimas",
		"ruta1": "Entrenadores en el camino: si te ven, te retan", "gimnasio": "Vence a los jardineros y reta a la líder Hiedra"}
	m.ui.title = {"t": 0.0, "dur": 3.5, "lines": [NOMBRE_MAPA.get(mapa, "").to_upper(), "Prueba 6", lema.get(mapa, "")]}
	m.play_music(m.L.get("musica", "pueblo"))
	_set_estado("mundo")
	guardar()
	if Config.aviso != "":
		var av: String = Config.aviso
		Config.aviso = ""
		_set_estado("dialogo")
		await m.ui.say("", av)
		await m.ui.close_dialog()
		_set_estado("mundo")
	if OS.get_environment("BOT") != "":
		_bot()

# ---------------------------------------------------------------- partida guardada y mapas
## todo lo que se guarda (ver partida.gd)
func estado_dict() -> Dictionary:
	if not equipo.is_empty():
		guardar_lider()
	var p := P.position / Main.T if P else Vector2.ZERO
	return {"mapa": mapa, "pos": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), P.view if P else "frente"],
		"equipo": equipo.duplicate(true), "mochila": mochila.duplicate(), "dinero": dinero,
		"tableros": tableros.duplicate(true), "ataques": ataques.duplicate(true), "flags": flags.duplicate()}

func _aplicar(d: Dictionary) -> void:
	equipo = []
	for e in d.get("equipo", []):
		equipo.append({"k": String(e.k), "nivel": int(e.nivel), "exp": int(e.exp), "hp": int(e.hp)})
	if equipo.is_empty():
		equipo = [{"k": inicial, "nivel": nivel_yo, "exp": 0, "hp": -1}]
	inicial = equipo[0].k
	nivel_yo = equipo[0].nivel
	exp_yo = equipo[0].exp
	_hp_yo = equipo[0].hp
	mochila = {}
	for k in d.get("mochila", {}):
		mochila[k] = int(d.mochila[k])
	for k in ["pocion", "superpocion", "esfera"]:
		if not mochila.has(k):
			mochila[k] = 0
	dinero = int(d.get("dinero", 3000))
	tableros = {}
	for k in d.get("tableros", {}):
		var ids: Array = []
		for n in d.tableros[k]:
			ids.append(int(n))
		tableros[k] = ids
	ataques = {}
	for k in d.get("ataques", {}):
		ataques[k] = Array(d.ataques[k])
	flags = d.get("flags", {}).duplicate()

func guardar() -> void:
	if OS.get_environment("NO_GUARDAR") != "" or equipo.is_empty():
		return
	Partida.escribir(estado_dict())
	_guardar_t = 0.0

## pasa a otro mapa: guarda y vuelve a armar la escena con el mapa nuevo
func cambiar_mapa(a: String, llegada: Array, aviso := "") -> void:
	_set_estado("trans")
	ctl.dir = Vector2.ZERO
	m.sfx("blip", -10.0)
	var tw: Tween = m.create_tween()
	tw.tween_property(m.ui, "fade_a", 1.0, 0.35)
	await tw.finished
	var d := estado_dict()
	d.mapa = a
	d.pos = llegada
	Partida.escribir(d)
	if OS.get_environment("BOT") != "":
		print("mapa: ", mapa, " -> ", a, " en ", llegada)
	if OS.get_environment("TRAMO") != "":   # grabación por tramos: cada mapa en su propio video
		await m.wait(0.3)
		m.get_tree().quit()
		return
	Config.mapa = a
	Config.llegada = llegada
	Config.aviso = aviso
	Config.modo = "jugar"
	Config.iniciado = true
	m.get_tree().change_scene_to_file("res://escenas/main.tscn")

func _armar_gente() -> void:
	for g in m.L.get("gente", []):
		var a: Actor = m.A.get(g.id)
		if a == null:
			continue
		if g.has("oculto_si") and flags.get(g.oculto_si, false):
			a.faded = true
			a.visible = false
			continue
		if g.has("ruta"):
			var pts: Array = []
			for q in g.ruta:
				pts.append(Vector2(q[0], q[1]))
			m._wander(a, pts, float(g.get("vel", 36)))
	for o in m.L.get("objetos", []):
		if flags.get(o.flag, false):
			continue
		var b = m.fx3._bill("fx_glow", Color(1, 0.95, 0.6, 0.9), 0.55)
		m.fx3.add_child(b)
		b.position = Vector3(o.x, 0.25, o.y)
		_objetos[o.flag] = b

func _g(id: String) -> Dictionary:
	for g in m.L.get("gente", []):
		if g.id == id:
			return g
	return {}

func _en_pasto(p: Vector2) -> bool:
	for r in m.L.get("pasto", []):
		if Rect2(r[0], r[1], r[2], r[3]).has_point(p):
			return true
	return false

func _centro_pasto() -> Vector2:
	if m.L.has("centro_pasto"):
		return Vector2(m.L.centro_pasto[0], m.L.centro_pasto[1])
	var p := P.position / Main.T
	return Vector2(m.L.get("centro_x", m.L.w / 2.0), clampf(p.y, 4.5, m.L.h - 4.5))

func _centro_combate() -> Vector2:
	if m.L.has("centro_combate"):
		return Vector2(m.L.centro_combate[0], m.L.centro_combate[1])
	return _centro_pasto()

## salidas del mapa: al entrar en el rectángulo, cambia de mapa o avisa y te devuelve
func _revisar_salidas(p: Vector2) -> bool:
	for s in m.L.get("salidas", []):
		var r := Rect2(s.rect[0], s.rect[1], s.rect[2], s.rect[3])
		if not r.has_point(p):
			continue
		if s.has("a"):
			cambiar_mapa(s.a, s.llegada)
			return true
		_avisar_salida(s)
		return true
	# puertas con interior (el gimnasio): se entra caminando hacia la puerta
	for b in m.L.buildings:
		if b.has("a") and ctl.dir.y < -0.3:
			var puerta := Vector2(b.x + b.door + 0.5, b.y + b.h + 0.2)
			if p.distance_to(puerta) < 0.55:
				cambiar_mapa(b.a, m.L.get("entrada_" + String(b.a), [7.5, 18.8, "espalda"]))
				return true
	return false

func _avisar_salida(s: Dictionary) -> void:
	_set_estado("dialogo")
	ctl.dir = Vector2.ZERO
	P.play("reposo")
	var txt: String = s.get("aviso", "")
	if s.has("aviso_flag") and flags.get(s.aviso_flag, false):
		txt = s.get("aviso_si", txt)
	await m.ui.say("", txt)
	await m.ui.close_dialog()
	var v: Array = s.vuelve
	P.at(Vector2(v[0], v[1]))
	P.face(v[2])
	_set_estado("mundo")

## entrenadores que te ven en su línea de vista vienen a retarte
func _vigilar() -> void:
	var p := P.position / Main.T
	var dirs := {"lado": Vector2(1, 0), "izq": Vector2(-1, 0), "frente": Vector2(0, 1), "espalda": Vector2(0, -1)}
	for g in m.L.get("gente", []):
		if not g.has("entrenador") or int(g.entrenador.get("ve", 0)) <= 0 or flags.get(g.entrenador.flag, false):
			continue
		var a: Actor = m.A.get(g.id)
		if a == null or a.faded:
			continue
		var gp := a.position / Main.T
		var dv: Vector2 = dirs.get(a.view, Vector2(0, 1))
		var rel := p - gp
		var lejos := rel.dot(dv)
		if lejos > 0.3 and lejos <= float(g.entrenador.ve) + 0.5 and absf(rel.cross(dv)) < 0.6:
			_retado(g, a)
			return

func _retado(g: Dictionary, a: Actor) -> void:
	_set_estado("trans")
	ctl.dir = Vector2.ZERO
	P.play("reposo")
	m.sfx("reto", -5.0)
	a.show_emote("!")
	await m.wait(0.8)
	var p := P.position / Main.T
	var gp := a.position / Main.T
	var hasta := p - (p - gp).normalized() * 1.0
	if gp.distance_to(hasta) > 0.2:
		await a.walk([hasta], 70.0)
	P.face_to(a.position)
	a.face_to(P.position)
	await _pelea_entrenador(g, a)

func _pelea_entrenador(g: Dictionary, a: Actor) -> void:
	_set_estado("dialogo")
	var e: Dictionary = g.entrenador
	for linea in e.intro:
		await m.ui.say(g.nombre, linea)
	await m.ui.close_dialog()
	_g_rival = g
	_cola = []
	for i in range(1, e.equipo.size()):
		_cola.append(e.equipo[i])
	await combate(e.equipo[0][0], int(e.equipo[0][1]), _centro_combate(), a)

func medallas() -> int:
	return 1 if flags.get("medalla_raiz", false) else 0

func objetivo() -> String:
	if not flags.get("tomas", false):
		return "Habla con Tomás frente al gimnasio y gánale un combate."
	if not flags.get("medalla_raiz", false):
		if mapa == "gimnasio":
			return "Vence a los jardineros y reta a la líder Hiedra, al fondo del gimnasio."
		return "Entrena en la Ruta 1 (al sur) y luego reta a Hiedra en el gimnasio. Sus ánimas son de Planta."
	return "¡Tienes la Medalla Raíz! Atrapa ánimas y completa tu equipo. (La Ruta 2 viene en otra prueba.)"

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
	guardar()

# ---------------------------------------------------------------- mundo
func _process(dt: float) -> void:
	if m == null:
		return
	match estado:
		"mundo":
			_caminar(dt)
			_guardar_t += dt
			if _guardar_t > 20.0:
				guardar()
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
		if _revisar_salidas(p):
			return
		if _en_pasto(p):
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
		_vigilar()
		if estado != "mundo":
			return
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
	for g in m.L.get("gente", []):
		var a: Actor = m.A.get(g.id)
		if a and not a.faded and p.distance_to(a.position / Main.T) < 1.7:
			return {"tipo": "persona", "g": g, "a": a}
	var pozo = m.L.get("pozo")
	if pozo != null and p.distance_to(Vector2(pozo[0], pozo[1])) < 1.6:
		return {"tipo": "pozo"}
	for o in m.L.get("objetos", []):
		if not flags.get(o.flag, false) and p.distance_to(Vector2(o.x, o.y)) < 1.0:
			return {"tipo": "objeto", "o": o}
	for b in m.L.buildings:
		var puerta := Vector2(b.x + b.door + 0.5, b.y + b.h + 0.3)
		if p.distance_to(puerta) < 1.0:
			return {"tipo": "puerta", "b": b}
	for c in m.L.get("carteles", []):
		if p.distance_to(Vector2(c.x, c.y)) < 1.0:
			return {"tipo": "cartel", "texto": c.texto}
	return {}

func _hablar(c: Dictionary) -> void:
	_set_estado("dialogo")
	P.play("reposo")
	match c.tipo:
		"persona":
			var a: Actor = c.a
			var g: Dictionary = c.g
			var anda: bool = a.get_meta("wander", false)
			if anda:
				m._stop_wander(a)
			a.face_to(P.position)
			P.face_to(a.position)
			if g.has("entrenador"):
				var e: Dictionary = g.entrenador
				if flags.get(e.flag, false):
					var tras: String = e.get("despues_medalla", e.despues) if flags.get("medalla_raiz", false) else e.despues
					await m.ui.say(g.nombre, tras)
				else:
					await _pelea_entrenador(g, a)
					return
			else:
				var d: Array = g.dice
				_hablando += 1
				await m.ui.say(g.nombre, d[_hablando % d.size()])
				if g.get("cura", false):
					_hp_yo = -1
					for e in equipo:
						e.hp = -1
					comp.flash = 1.0
					m.fx3.liberar(comp)
					m.sfx("aparece", -8.0)
					await m.ui.say(g.nombre, "Descansa un momento… ¡Listo! Tu equipo recuperó toda su energía.")
			if anda:
				_reanudar(g, a)
		"pozo":
			await m.ui.say("", "Bebes agua fresca del pozo. Todo tu equipo recupera su energía.")
			comp.flash = 1.0
			m.fx3.liberar(comp)
			_hp_yo = -1
			for e in equipo:
				e.hp = -1
		"objeto":
			var o: Dictionary = c.o
			flags[o.flag] = true
			mochila[o.item] = mochila.get(o.item, 0) + int(o.n)
			if _objetos.has(o.flag):
				m.fx3._fin(_objetos[o.flag])
				_objetos.erase(o.flag)
			m.sfx("aparece", -8.0)
			await m.ui.say("", "¡Encontraste %s × %d! Lo guardas en la mochila." % [OBJETO_NOMBRE.get(o.item, o.item), int(o.n)])
			guardar()
		"puerta":
			if c.b.has("a"):
				await m.ui.close_dialog()
				cambiar_mapa(c.b.a, [7.5, 18.8, "espalda"])
				return
			await m.ui.say("", "La puerta está cerrada. (Este interior viene en otra prueba.)")
		"cartel":
			await m.ui.say("", c.texto)
	await m.ui.close_dialog()
	_set_estado("mundo")

func _reanudar(g: Dictionary, a: Actor) -> void:
	await m.wait(1.5)
	var pts: Array = []
	for q in g.ruta:
		pts.append(Vector2(q[0], q[1]))
	m._wander(a, pts, float(g.get("vel", 36)))

func _salvaje() -> void:
	var lista: Array = m.L.get("salvajes", [])
	if lista.is_empty():
		return
	var total := 0.0
	for s in lista:
		total += float(s[3])
	var r := rng.randf() * total
	var elegido: Array = lista[0]
	for s in lista:
		r -= float(s[3])
		if r <= 0.0:
			elegido = s
			break
	_salvaje_ahora = true
	_g_rival = {}
	_cola = []
	await combate(elegido[0], rng.randi_range(int(elegido[1]), int(elegido[2])), _centro_pasto(), null)   # vuelve al empezar la pelea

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
	_pos_antes = [P.position, P.view, entrenador.position if entrenador else Vector2.ZERO]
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
	yo.tal = Constelacion.talentos(inicial, tableros.get(inicial, []))
	yo.contra_t = 0.0
	yo.regen = 0.0
	var bo := Constelacion.bonos(inicial, tableros.get(inicial, []))
	yo.atk *= 1.0 + bo.atk + bo.esp
	yo.def *= 1.0 + bo.def
	# PS (+3 % por nodo) y Vitalidad (+6 % por rango) suben la vida máxima; Velocidad (+3 % por
	# nodo) hace que tu ánima se mueva y recargue más rápido
	yo.max = int(round(yo.max * (1.0 + bo.hp + 0.06 * _tal(yo, "vitalidad"))))
	yo.hp = mini(_hp_yo, yo.max) if _hp_yo > 0 else yo.max
	yo.velx = 1.0 + bo.vel
	ri = _luchador(_rival_actor, k, nivel, "der")
	if yo.tal.clave and yo.tal.tablero in ["psiqui", "tofu"]:   # Mente Serena / Tercer Ojo: intimida al rival
		ri.atk *= 0.85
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
		m.ui.show_big("¡%s te desafía!" % _g_rival.get("entrenador", {}).get("titulo", "Tomás"), Color("#ffd27a"), 1.3)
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
	_mover(yo, ctl.dir * 165.0 * yo.get("velx", 1.0), dt)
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
	mv.cd = d[3] * (1.0 - 0.06 * _tal(f, "celeridad")) / f.get("velx", 1.0)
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
		"esporas":
			m.sfx("aparece", -6.0); A.runa(s, t)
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
	if f == yo and yo.tal.get("clave", false) and yo.tal.tablero in ["umbrin", "parker"] and d[1] == "sombra":
		extra *= 1.15
	if o == yo:
		extra *= 1.0 - 0.05 * _tal(yo, "piel")
		if yo.tal.get("clave", false) and yo.tal.tablero in ["guijin", "buppa"] and ef > 1.0:
			extra *= 0.8
	var critico := rng.randf() < 0.08 + 0.05 * _tal(f, "ferocidad")
	# el nivel pesa: cada nivel de diferencia es un 6 % más (o menos) de daño
	var por_nivel := clampf(1.0 + 0.06 * (int(f.nivel) - int(o.nivel)), 0.55, 1.7)
	var dmg := int(round(d[2] * 0.2 * f.atk / o.def * ef * extra * por_nivel * rng.randf_range(0.85, 1.0) * (1.5 if critico else 1.0))) + 1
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
		if _entrenador and not _cola.is_empty():
			await _siguiente_rival()
			return
	else:
		m.ui.show_big("%s no puede más…" % yo.nombre, Color("#ffb0a0"), 1.8)
		await m.wait(2.0)
		_hp_yo = -1
		for e in equipo:
			e.hp = -1
	await _volver(gana, pierde)
	var g := _g_rival
	_entrenador = null
	_g_rival = {}
	_cola = []
	if not g.is_empty() and gana == yo:
		var e: Dictionary = g.entrenador
		flags[e.flag] = true
		var premio := int(e.get("premio", 0))
		dinero += premio
		_set_estado("dialogo")
		await m.ui.say(g.nombre, e.pierde)
		if e.get("lider", false):
			m.play_music("victoria")
			m.ui.show_big("¡MEDALLA RAÍZ!", Color("#ffe080"), 2.4)
			m.sfx("aparece", -4.0)
			await m.ui.say("", "Recibes la MEDALLA RAÍZ y %d monedas. La ves en tu Ficha de entrenador." % premio)
		elif premio > 0:
			await m.ui.say("", "Recibes %d monedas." % premio)
		await m.ui.say(g.nombre, e.despues)
		await m.ui.close_dialog()
	elif gana != yo:
		if mapa != "villa":
			cambiar_mapa("villa", [18.0, 16.9, "frente"], "Corres al pozo de Villa Musgo con %s. Después de un poco de agua fresca, todo tu equipo vuelve a estar listo." % yo.nombre)
			return
		_set_estado("dialogo")
		await m.ui.say("", "Corres al pozo con %s. Después de un poco de agua fresca, vuelve a estar lista." % yo.nombre)
		await m.ui.close_dialog()
	guardar()
	_set_estado("mundo")

## el entrenador saca a su siguiente ánima, en la misma arena
func _siguiente_rival() -> void:
	var sig: Array = _cola.pop_front()
	var viejo := _rival_actor
	await m.wait(0.4)
	if viejo:
		viejo.faded = true
	m.play_music("combate")
	m.ui.show_big("¡%s saca a %s!" % [_g_rival.nombre, ANIMA[sig[0]][0]], Color("#ffd27a"), 1.4)
	_rival_actor = m.actor("rival", "animas", sig[0], _cx / Main.T + Vector2(2.7, 0.2), "izq")
	_rival_actor.appear = 0.0
	ri = _luchador(_rival_actor, sig[0], int(sig[1]), "der")
	yo.nivel = nivel_yo
	_por_especie(ri)
	ri.strafe = -1.0
	m.bur = _rival_actor
	comp.play("reposo")
	await m._release(_rival_actor)
	m.ui.set_hp("izq", yo.nombre.to_upper(), nivel_yo, yo.hp, yo.max, Color(TIPO_COL[yo.tipos[0]]))
	m.ui.set_hp("der", ri.nombre.to_upper(), ri.nivel, ri.hp, ri.max, Color(TIPO_COL[ri.tipos[0]]))
	m.create_tween().tween_property(m.ui, "hp_on", 1.0, 0.3)
	activo = true
	_set_estado("combate")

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
	elif not _pos_antes.is_empty():   # de vuelta adonde estabas antes del combate
		P.position = _pos_antes[0]
		P.view = _pos_antes[1]
	if _entrenador and not _g_rival.is_empty():
		_entrenador.at(Vector2(_g_rival.x, _g_rival.y))
		_entrenador.face(_g_rival.vista)
	elif _entrenador and not _pos_antes.is_empty():
		_entrenador.position = _pos_antes[2]
		_entrenador.face_to(P.position)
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
		if not is_inside_tree():
			return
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
	while estado != e and is_inside_tree():
		await m.get_tree().process_frame

func _pelear_bot() -> void:
	ctl.bot = true
	var orden := [0, 1, 0, 2, 0, 3, 1, 0]
	var n := 0
	var t := 0.0
	while (estado == "combate" or estado == "trans") and is_inside_tree():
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
		nivel_yo = 16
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
		combate(rv if rv != "" else "burbujo", 6, _centro_pasto(), null)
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
	if OS.get_environment("BOT") == "medir":   # camina por el mapa y mide cuadros y dibujos
		ctl.bot = true
		var llamadas: Array = []
		var p0 := P.position / Main.T
		var pts := {"villa": [Vector2(15, 21.3), Vector2(15, 13.5), Vector2(20, 13.5), Vector2(15, 13.5)],
			"ruta1": [Vector2(10, 4), Vector2(11.4, 14), Vector2(11.4, 24), Vector2(11.4, 14)],
			"gimnasio": [Vector2(5.0, 17.4), Vector2(10.0, 17.4), Vector2(7.5, 16.6), Vector2(7.5, 18.6)]}
		if m.medidor:
			m.medidor.tiempos = PackedFloat32Array()
		for q in pts.get(mapa, [p0]):
			var t := 0.0
			while t < 6.0 and (P.position / Main.T).distance_to(q) > 0.3:
				ctl.dir = (q - P.position / Main.T).normalized()
				llamadas.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
				t += get_process_delta_time()
				await m.get_tree().process_frame
		ctl.dir = Vector2.ZERO
		llamadas.sort()
		var r: Dictionary = m.medidor.resumen() if m.medidor else {}
		print("MEDIR mapa=%s fps_prom=%d fps_peor=%d dibujos_mediana=%d dibujos_max=%d" % [mapa, roundi(r.get("prom", 0)), roundi(r.get("peor1", 0)), llamadas[llamadas.size() / 2], llamadas[-1]])
		m.get_tree().quit()
		return
	if OS.get_environment("BOT") == "mapas":   # recorre Villa, Ruta 1 y el gimnasio (prueba y video)
		await _bot_mapas()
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

## Cada mapa se vuelve a armar al entrar, así que el jugador automático decide según el mapa y lo hecho.
func _bot_mapas() -> void:
	ctl.bot = true
	if OS.get_environment("NIVEL") != "" and not flags.get("bot_nivel", false):
		nivel_yo = int(OS.get_environment("NIVEL"))
		flags["bot_nivel"] = true
	print("bot mapas: en ", mapa, " flags ", flags.keys(), " nivel ", nivel_yo, " equipo ", equipo.size())
	await m.wait(1.0)
	match mapa:
		"villa":
			if flags.get("medalla_raiz", false):
				await _ir(Vector2(14.5, 8.6))
				await _ir(Vector2(16.4, 8.6))
				_boton("hablar")   # cartel del gimnasio
				await m.wait(1.0)
				_boton("a"); _boton("a")
				await _esperar_estado("mundo")
				_abrir_menu()
				await m.wait(1.2)
				_menu._mostrar("tarjeta")
				await m.wait(2.0)
				_menu._cerrar()
				await _esperar_estado("mundo")
				print("bot mapas: FIN medallas=", medallas(), " dinero=", dinero, " nivel=", nivel_yo, " guardada: ", Partida.resumen())
				if m.medidor:
					m.medidor.mostrar_resumen()
				await m.wait(1.0)
				m.get_tree().quit()
				return
			if not flags.get("tomas", false):
				await _ir(Vector2(24.5, 21.35))
				await _ir(Vector2(15.0, 21.35))
				await _ir(Vector2(15.0, 13.5))
				await _ir(Vector2(17.1, 13.5))
				await _ir(Vector2(17.1, 10.4))
				_boton("hablar")
				await _avanzar_dialogos("combate")
				await _pelear_bot()
				await _avanzar_dialogos("mundo")
			if not flags.get("r1_leo", false):
				await _ir(Vector2(17.1, 13.5))
				await _ir(Vector2(17.1, 16.9))
				await _ir(Vector2(18.0, 16.9))
				_boton("hablar")   # el pozo cura antes de salir
				await _avanzar_dialogos("mundo")
				await _ir(Vector2(15.0, 16.9))
				await _ir(Vector2(15.0, 21.6))
				await _ir(Vector2(14.9, 23.9), 4.0)   # salida al sur
				return
			# de vuelta de la ruta: al gimnasio
			await _ir(Vector2(15.0, 13.5))
			await _ir(Vector2(14.5, 8.2))
			await _ir(Vector2(14.5, 6.9), 3.0)
		"ruta1":
			if not flags.get("r1_leo", false):
				await _ir(Vector2(10.0, 4.0))
				await _ir(Vector2(11.4, 8.0))
				await _ir(Vector2(11.4, 13.0), 8.0)   # Sara lo ve al pasar
				await _pelea_vista()
				await _ir(Vector2(11.4, 16.5))
				await _ir(Vector2(10.4, 21.0))
				await _ir(Vector2(10.4, 26.0), 8.0)   # Leo
				await _pelea_vista()
				await _ir(Vector2(10.4, 29.2))
				await _ir(Vector2(15.4, 30.2))
				await _ir(Vector2(16.4, 30.7))
				_boton("hablar")   # la poción
				await _avanzar_dialogos("mundo")
			await _ir(Vector2(10.4, 29.2))
			await _ir(Vector2(10.4, 21.0))
			await _ir(Vector2(11.4, 16.5))
			await _ir(Vector2(11.4, 8.0))
			await _ir(Vector2(10.0, 4.0))
			await _ir(Vector2(9.9, 0.1), 4.0)   # salida al norte
		"gimnasio":
			if not flags.get("medalla_raiz", false):
				await _ir(Vector2(6.7, 18.8))
				_boton("hablar")   # la guía cura al equipo
				await _avanzar_dialogos("mundo")
				await _ir(Vector2(7.5, 14.0), 8.0)   # Olmo y Flor lo ven
				await _pelea_vista()
				await _ir(Vector2(7.5, 11.0), 6.0)
				await _pelea_vista()
				if OS.get_environment("TRAMO") != "" and not flags.get("bot_tramo_gim", false):
					flags["bot_tramo_gim"] = true   # el tramo de Hiedra va en otro video
					guardar()
					await m.wait(1.0)
					m.get_tree().quit()
					return
				await _ir(Vector2(7.5, 16.0))
				await _ir(Vector2(6.7, 18.8))
				_boton("hablar")   # cura otra vez antes de la líder
				await _avanzar_dialogos("mundo")
				await _ir(Vector2(7.5, 9.3))
				await _ir(Vector2(7.5, 3.7))
				_boton("hablar")
				await _avanzar_dialogos("combate")
				await _pelear_bot()
				await _avanzar_dialogos("mundo")
			await _ir(Vector2(7.5, 9.3))
			await _ir(Vector2(7.5, 19.8), 8.0)   # salida

## si un entrenador lo vio, pasa los diálogos y pelea
func _pelea_vista() -> void:
	await m.wait(0.3)
	if estado == "mundo":
		return
	await _avanzar_dialogos("combate")
	await _pelear_bot()
	await _avanzar_dialogos("mundo")

func _avanzar_dialogos(hasta: String) -> void:
	var t := 0.0
	while estado != hasta and t < 90.0 and is_inside_tree():
		if m.ui.dlg_on:
			await m.wait(0.9)
			if m.ui.dlg_on:
				_boton("a")
		await m.get_tree().process_frame
		t += get_process_delta_time()
