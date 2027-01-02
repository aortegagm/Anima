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
var _con_carga := OS.get_environment("BOT") == ""   # el jugador automático ataca al tiro, sin cargar
var _captura := false         # modo captura: mueves al entrenador y lanzas la esfera en arco (js/capture.js)
var _cap := {}                # {carga, stun, cd, vuelo, mira}
var _chg := {}                # ataque que se está cargando: {i, t, snd}
var _syn := 0.0               # Sinergia de tu ánima (0-100): se llena con el tiempo y al pelear
var _syn_ri := 0.0            # la del rival (solo entrenadores, líderes y jefes)
var duo := {}                 # tu segunda ánima cuando entra a ayudar (Dúo)
var duo_ri := {}              # la segunda ánima del entrenador rival, cuando la llama
var _duo_ri_usos := 0
var _duo_usos := 0
var _huidas := 0              # intentos de huir en este combate (cada uno es más fácil)
var _pociones_ri := 0         # Hiperpociones que le quedan al líder o jefe
var _furia_t := 0.0           # jefes en furia: cada tanto caen peligros en la arena
var _cruje := 0.0             # cada cuánto cruje el pasto alto al pisarlo
var terreno: Terreno          # fuego en la hierba y agua electrificada durante los combates (terreno.gd)
var rutinas: Rutinas          # lo que hace cada habitante según la hora (rutinas.gd)
var fauna: Fauna              # ánimas salvajes que se ven en la hierba (fauna.gd)
var vida: Vida                # mundo vivo: rutinas para todos, saludos, conversaciones, entrenadores activos (vida.gd)
var sigilo := false           # caminar agachado: te detectan mucho menos
var _tiro := {}               # lanzar en el mapa: {carga, vuelo, mira}
var activo := false           # hay combate en curso (main.gd le pasa los golpes)
var rng := RandomNumberGenerator.new()
var _rastro: Array = []       # posiciones recientes del jugador (para que el ánima lo siga)
var _paso := 0.0              # casillas caminadas dentro del pasto
var flags := {}               # lo que ya pasó: tomas, medalla_raiz, entrenadores vencidos, objetos recogidos
var _gano_tomas: bool:
	get:
		return flags.get("tomas", false)
var mapa := "villa_musgo"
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
var t_combate := 0.0          # segundos desde que empezó el combate (Esfera Rápida)
var _atrapando := false
const MAX_EQUIPO := 6

func exp_necesaria() -> int:
	return nivel_yo * 12

const VEL_MUNDO := 3.4        # casillas por segundo
static func nombre_mapa(id: String) -> String:
	var f := "res://datos/mapas/%s.json" % Config.MAPA_VIEJO.get(id, id)
	if not FileAccess.file_exists(f):
		return ""
	return String(Arte.json(f).get("nombre", ""))
var _farol: OmniLight3D = null
var _legendario := ""          # legendario con el que peleas ahora
var _disp := -1                # disparador que pisas ahora (para no repetirlo)
var caja: Array = []          # ánimas guardadas en la PC
static var _bot_ataque_hecho := false
var _alfa := false             # el salvaje de ahora es un alfa (más fuerte, más grande, suelta mejor botín)
var _jefe_grieta := {}         # el alfa colosal del fondo de la grieta (persona del mapa)
## equipamiento del entrenador (botin.gd): lo puesto, la bolsa, los fragmentos y el número de la próxima pieza
var gear := {"eq": {}, "bolsa": [], "frag": 0, "sig": 1}
var _tras_menu := ""           # mensaje y salida de la grieta elegidos en el menú
var _hora_t := 0.0
var vistos := {}
var visitados := {}           # mapa de la región: lugares donde ya estuviste              # Códice: especies que ya viste en combate
var nodos_rec := {}            # recolección: "mapa:x:y" -> minuto en que vuelve a crecer
var misiones := {}             # encargos: id -> active | done (misiones.gd)
var _marcas_t := 0.0
var stats := {}                # récords (grietas completadas…)

# ---------------------------------------------------------------- ataques
## nombre, tipo, potencia, recarga (s), forma (dist = a distancia, cerca = cuerpo a cuerpo,
## zona = marca en el suelo, propio = sobre sí mismo), golpe (s, solo para los de la prueba 5)
const MOV_BASE := {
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
const ANIMA_BASE := {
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
# ---------------------------------------------------------------- datos del juego de JavaScript
## Todas las ánimas y ataques del juego (datos/js, sacados con tools/exportar_js.js). Los de arriba
## (_BASE) mandan: son los que ya tienen su efecto propio. El resto toma el efecto de uno parecido.
static var ANIMA: Dictionary = _armar_anima()
static var MOV: Dictionary = _armar_mov()
static var EVO: Dictionary = _armar_evo()
## ataque del juego JS -> efecto que usa aquí
static var VIS := {}

static func _js(n: String):
	return JSON.parse_string(FileAccess.get_file_as_string("res://datos/js/%s.json" % n))

static func _armar_mov() -> Dictionary:
	var out := MOV_BASE.duplicate()
	var js: Dictionary = _js("moves")
	for k in js:
		if out.has(k):
			continue
		var d: Dictionary = js[k]
		var forma := "dist"
		match String(d.get("kind", "proj")):
			"melee", "dash":
				forma = "cerca"
			"area", "ring":
				forma = "zona"
			"buff", "heal", "stealth", "blink":
				forma = "propio"
		out[k] = [d.name, d.type, int(d.get("pow", 0)), maxf(1.0, float(d.get("cd", 2.0)) * 1.5), forma, 0.0]
		VIS[k] = _visual(String(d.type), String(d.get("kind", "proj")), d)
	return out

## efecto parecido según tipo y forma
static func _visual(t: String, kind: String, d: Dictionary) -> String:
	if kind == "heal":
		return "rocio"
	if kind in ["buff", "stealth", "blink"]:
		return "coraza" if t in ["roca", "bicho", "agua", "planta"] or d.has("def") else "aura"
	if kind == "dash":
		return "carga"
	var cerca := kind == "melee"
	var zona := kind in ["area", "ring"]
	match t:
		"fuego":
			return "colmillo" if cerca else ("brasas" if zona else ("lanzallamas" if kind == "beam" else "ascua"))
		"agua":
			return "zarpazo" if cerca else ("remolino" if zona else ("chorro" if kind == "beam" else "burbuja"))
		"planta":
			return "zarpazo" if cerca else ("raices" if zona else "hoja")
		"electrico":
			return "zarpazo" if cerca else ("rayo" if zona else "cadena")
		"roca":
			return "zarpazo" if cerca else ("terremoto" if kind == "ring" else "meteoro")
		"viento":
			return "zarpazo" if cerca else "tornado"
		"bicho":
			return "zarpazo" if cerca else "enjambre"
		"sombra":
			return "garra_umbria" if cerca else "sombra"
		"mente":
			return "zarpazo" if cerca else "runa"
	return "zarpazo" if cerca else "carga"

static func _armar_anima() -> Dictionary:
	var out := ANIMA_BASE.duplicate()
	var js: Array = _js("species_list")
	for s in js:
		if out.has(s.key):
			continue
		out[s.key] = [s.name, s.types, _aprende(s.learn, 100)]
	return out

## cuántos ataques lleva cada ánima al combate (pedido de Alejandro: 3 y Esquivar, para pensar cada uno)
const MAX_ATQ := 3
## ritmo del combate: las recargas duran más y el rival piensa más antes de atacar
const RITMO_CD := 1.6

## los últimos 3 ataques que sabe a ese nivel
static func _aprende(learn: Array, nivel: int) -> Array:
	var sabe: Array = []
	for l in learn:
		if int(l.lv) <= nivel and not sabe.has(l.m):
			sabe.append(l.m)
	return sabe.slice(maxi(0, sabe.size() - MAX_ATQ))

static func _armar_evo() -> Dictionary:
	var out := {}
	for s in _js("species_list"):
		if not (s.get("evo") is Dictionary):
			continue
		var e: Dictionary = s.evo
		if e.has("to"):
			out[s.key] = [e.to, int(e.get("lv", 0))]
		elif e.has("branch"):   # dos formas posibles (js/game.js evoTarget)
			out[s.key] = ["", int(e.get("lv", 999)), e.branch]
	return out

## en qué evoluciona ahora (o "" si todavía no): inst = {k, nivel, vinculo, estilo_imp, estilo_tem}
static func evo_destino(inst: Dictionary, objeto := "", en_cueva := false, de_dia := true) -> String:
	var e: Array = EVO.get(inst.k, [])
	if e.is_empty():
		return ""
	if e[0] != "":
		return e[0] if objeto == "" and int(inst.nivel) >= e[1] else ""
	var br: Dictionary = e[2]
	if br.crit == "item":
		if objeto == br.get("ia", ""):
			return br.a
		if objeto == br.get("ib", ""):
			return br.b
		return ""
	if objeto != "" or int(inst.nivel) < e[1]:
		return ""
	match String(br.crit):
		"style":
			return br.a if int(inst.get("imp", 0)) >= int(inst.get("tem", 0)) else br.b
		"time":
			return br.a if de_dia else br.b
		"stat":
			var st := Menu.stats(inst.k, int(inst.nivel))
			return br.a if st.atk > st.def else br.b
		"bond":
			return br.a if int(inst.get("vinculo", 0)) >= 110 else br.b
		"place":
			return br.a if en_cueva else br.b
	return ""

## ataques de una especie a cierto nivel (ánimas salvajes y de entrenadores)
static func movs_nivel(k: String, nivel: int) -> Array:
	if ANIMA_BASE.has(k):
		return ANIMA_BASE[k][2].slice(0, MAX_ATQ)
	for s in _js_especies():
		if s.key == k:
			var r := _aprende(s.learn, nivel)
			return r if not r.is_empty() else ["zarpazo"]
	return ["zarpazo"]

## el mapa actual es una cueva (para evoluciones y combates)
func L_cueva() -> bool:
	return bool(m.L.get("cueva", false)) if m and m.get("L") is Dictionary else false

static var _esp_cache: Array = []
static func _js_especies() -> Array:
	if _esp_cache.is_empty():
		_esp_cache = _js("species_list")
	return _esp_cache
const EVOLUCIONADAS := ["mistofa", "buclon", "gatumbra"]
const SALVAJES := ["rabin", "pipio", "larvita", "hongui", "semillin", "voltin", "brisin", "guijin", "umbrin", "murcin", "psiqui", "escamin"]

# ---------------------------------------------------------------- arranque
func _set_estado(e: String) -> void:
	if OS.get_environment("BOT") != "":
		print("jugar: ", estado, " -> ", e, "  t=%.1f" % (Time.get_ticks_msec() / 1000.0))
	estado = e
	if m and m.ui and m.mundo:
		aplicar_hora()

func empezar(main_node, ini: String) -> void:
	m = main_node
	if OS.get_environment("HORA") != "":   # para probar: HORA=20 (de noche), CLIMA=lluvia
		Reloj.t = float(OS.get_environment("HORA")) * 60.0
	if OS.get_environment("CLIMA") != "":
		Reloj.clima = OS.get_environment("CLIMA")
	inicial = ini
	equipo = [{"k": ini, "nivel": nivel_yo, "exp": 0, "hp": -1}]
	rng.randomize()
	mapa = m.L.get("id", "villa_musgo")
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
	ctl.tocar_en = m.ui.tocar
	for r in m.L.get("pasto", []):
		m.mundo.pasto_alto(Rect2(r[0], r[1], r[2], r[3]))
	# dónde aparece: al cambiar de mapa, en la entrada; al continuar, donde guardó; si no, al inicio
	var donde: Array = m.L.get("inicio", [2.5, 2.7, "frente"] if mapa == "casa_jugador" else [m.L.w / 2.0, m.L.h / 2.0, "frente"])
	if guardada.is_empty() and mapa == "villa_musgo" and not m.L.has("inicio"):
		donde = [24.5, 20.6, "frente"]
	if Config.llegada != null:
		donde = Config.llegada
	elif not guardada.is_empty() and guardada.get("mapa", "") == mapa and guardada.has("pos"):
		donde = guardada.pos
	Config.llegada = null
	Config.continuar = false
	P.at(Vector2(donde[0], donde[1]))
	P.face(donde[2] if donde.size() > 2 else "frente")
	var atras := {"frente": Vector2(1.0, -0.4), "espalda": Vector2(0.3, 1.2), "lado": Vector2(-1.2, 0), "izq": Vector2(1.2, 0)}
	comp = m.actor("comp", "animas", inicial, Vector2(donde[0], donde[1]) + atras.get(P.view, Vector2(0, 0.7)), P.view)
	comp.z_bias = -0.05   # si quedan en el mismo punto, tu ánima va detrás de ti
	if guardada.is_empty() and mapa == "casa_jugador":
		pass   # partida nueva: todavía no tienes ánima (te la da la Profesora)
	elif not guardada.is_empty() and not flags.has("got_starter") and not guardada.get("flags", {}).has("met_prof"):
		flags["got_starter"] = true   # partidas de antes de la historia: ya tenían su ánima
	if not flags.get("got_starter", false):
		comp.visible = false
		comp.faded = true
	if m.L.get("cueva", false):   # en las cuevas llevas una luz cálida (una sola luz real, la sigue)
		_farol = OmniLight3D.new()
		_farol.light_color = Color("#ffd8a0")
		_farol.light_energy = 2.2 if puede_campo("iluminar") else 1.3
		_farol.omni_range = 7.0 if puede_campo("iluminar") else 4.5
		_farol.shadow_enabled = false
		m.mundo.add_child(_farol)
	_armar_gente()
	for n in Recoleccion.nodos(mapa):
		m.mundo.nodo_rec(int(n[0]), int(n[1]), n[2], Recoleccion.listo(self, n))
		m._obst.append(["recoleccion", n[0] + 0.15, n[1] + 0.25, n[0] + 0.85, n[1] + 0.8])
	m.atq = Ataques.new(m.fx3, m)
	var reg := Region.de(mapa)
	if reg != "":
		visitados[reg] = true
	aplicar_hora()
	m.cam_follow = P
	m.cam.position = P.position
	m.cam_to(P.position / Main.T)
	m.cam_follow = P
	m.cam_speed = 4.0
	m.mundo.dist = _dist_mundo()
	if m.medidor:
		m.medidor.fase = "cargando mapa"
	m.ui.fade_a = 1.0
	var cb3: Basis = m.mundo.cam3.global_transform.basis
	var piezas: Array = []
	m.atq.precalentar(m.mundo.cam3.global_position - cb3.z * 12.0, piezas)
	await m.fx3.precalentar()
	for pz in piezas:
		m.fx3._fin(pz)
	# Tapado con negro, el mapa se dibuja unos cuadros: así el navegador prepara sus texturas y
	# sombreadores sin que se vea la pausa. Después se destapa.
	for i in 4:
		await Engine.get_main_loop().process_frame
	if not is_inside_tree():
		return
	if m.medidor:
		m.medidor.fin_carga()
	m.create_tween().tween_property(m.ui, "fade_a", 0.0, 0.35)
	var previo := "res://datos/mapas/%s.json" % Config.mapa_previo
	var de_adentro := Config.mapa_previo != "" and FileAccess.file_exists(previo) and str(Arte.json(previo).get("padre", "")) == mapa
	if not m.L.get("interior", false) and not de_adentro:
		m.ui.title = {"t": 0.0, "dur": 3.0, "lines": [String(m.L.get("nombre", "")).to_upper(), "", objetivo() if m.L.has("salvajes") else ""]}
	_aplicar_quitados()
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
	if Config.recorrido:
		_recorrido()
	elif OS.get_environment("BOT") != "":
		_bot()

# ---------------------------------------------------------------- partida guardada y mapas
## todo lo que se guarda (ver partida.gd)
func estado_dict() -> Dictionary:
	if not equipo.is_empty():
		guardar_lider()
	var p := P.position / Main.T if P else Vector2.ZERO
	var mp := mapa
	var pos := [snappedf(p.x, 0.01), snappedf(p.y, 0.01), P.view if P else "frente"]
	if mapa == "dng" and not Config.grieta.is_empty():   # dentro de una grieta se guarda la entrada
		var r: Array = Config.grieta.ret
		mp = r[0]
		pos = [r[1], r[2], "frente"]
	return {"mapa": mp, "pos": pos, "gear": gear.duplicate(true), "stats": stats.duplicate(), "misiones": misiones.duplicate(), "nodos": nodos_rec.duplicate(), "vistos": vistos.duplicate(), "visitados": visitados.duplicate(), "dia": Reloj.dia, "clima": Reloj.clima,
		"equipo": equipo.duplicate(true), "mochila": mochila.duplicate(), "dinero": dinero,
		"tableros": tableros.duplicate(true), "ataques": ataques.duplicate(true), "flags": flags.duplicate(),
		"caja": caja.duplicate(true), "minutos": Reloj.t, "repelente": repelente_pasos}

func _aplicar(d: Dictionary) -> void:
	equipo = []
	for e in d.get("equipo", []):
		equipo.append({"k": String(e.k), "nivel": int(e.nivel), "exp": int(e.exp), "hp": int(e.hp), "obj": String(e.get("obj", "")),
			"imp": int(e.get("imp", 0)), "tem": int(e.get("tem", 0)), "vinculo": int(e.get("vinculo", 70))})
	caja = []
	for e in d.get("caja", []):
		caja.append({"k": String(e.k), "nivel": int(e.nivel), "exp": int(e.exp), "hp": -1, "obj": String(e.get("obj", ""))})
	Reloj.t = float(d.get("minutos", Reloj.t))
	repelente_pasos = int(d.get("repelente", 0))
	if equipo.is_empty():
		equipo = [{"k": inicial, "nivel": nivel_yo, "exp": 0, "hp": -1}]
	inicial = equipo[0].k
	nivel_yo = equipo[0].nivel
	exp_yo = equipo[0].exp
	_hp_yo = equipo[0].hp
	mochila = {}
	for k in d.get("mochila", {}):
		mochila[k] = int(d.mochila[k])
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
	for k in flags.keys():   # cofres y jefes de grietas: se reinician al salir
		if String(k).begins_with("dng_"):
			flags.erase(k)
	var gg: Dictionary = d.get("gear", {})
	gear = {"eq": gg.get("eq", {}).duplicate(true), "bolsa": Array(gg.get("bolsa", [])).duplicate(true), "frag": int(gg.get("frag", 0)), "sig": int(gg.get("sig", 1))}
	stats = d.get("stats", {}).duplicate()
	misiones = d.get("misiones", {}).duplicate()
	nodos_rec = d.get("nodos", {}).duplicate()
	vistos = d.get("vistos", {}).duplicate()
	visitados = d.get("visitados", {}).duplicate()
	if not d.has("visitados"):   # partidas de antes del mapa: lo que ya seguro recorriste
		visitados["pueblo_alba"] = true
		for par in [["badge1", "villa_musgo"], ["badge2", "ciudad_roca"], ["badge3", "puerto_marea"]]:
			if flags.get(par[0], false):
				visitados[par[1]] = true
	Reloj.dia = int(d.get("dia", Reloj.dia))
	Reloj.clima = str(d.get("clima", Reloj.clima))
	if flags.get("medalla_raiz", false):
		flags["badge1"] = true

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
	if a != "dng":   # a una grieta: la partida sigue apuntando a la entrada
		d.mapa = a
		d.pos = llegada
	Partida.escribir(d)
	if OS.get_environment("BOT") != "":
		print("mapa: ", mapa, " -> ", a, " en ", llegada)
	if OS.get_environment("TRAMO") != "":   # grabación por tramos: cada mapa en su propio video
		await m.wait(0.3)
		m.get_tree().quit()
		return
	Config.mapa_previo = mapa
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
		if not _visible(g):
			a.faded = true
			a.visible = false
			continue
		if g.has("ruta") and not Rutinas.tiene(g):
			var pts: Array = []
			for q in g.ruta:
				pts.append(Vector2(q[0], q[1]))
			m._wander(a, pts, float(g.get("vel", 36)))
	for o in m.L.get("objetos", []):
		if flags.get(o.flag, false) or o.get("oculto", false):
			continue
		var b = m.fx3._bill("fx_glow", Color(1, 0.95, 0.6, 0.9), 0.55)
		m.fx3.add_child(b)
		b.position = Vector3(o.x, 0.25, o.y)
		_objetos[o.flag] = b
	rutinas = Rutinas.new(self)
	vida = Vida.new(self)
	vida.preparar(rutinas)
	rutinas.armar()
	vida.armar()
	fauna = Fauna.new(self)
	fauna.armar()
	sigilo = false
	_tiro = {"carga": -1.0, "vuelo": false, "mira": null}
	terreno = Terreno.new(self)
	m.mundo.add_child(terreno)

## se ve según lo que ya pasó (oculto_si / muestra_si del juego)
func _visible(g: Dictionary) -> bool:
	if g.has("oculto_si") and flags.get(g.oculto_si, false):
		return false
	if g.has("muestra_si") and not flags.get(g.muestra_si, false):
		return false
	return true

## obstáculos quitados con Cortar o Romper (se guardan por mapa)
func _aplicar_quitados() -> void:
	m.quitados = {}
	for k in flags:
		if String(k).begins_with("quitado:%s:" % mapa):
			var t := String(k).get_slice(":", 2)
			m.quitados[t] = true
			var n = m.mundo.quitables.get(t)
			if n:
				n.visible = false

func _g(id: String) -> Dictionary:
	for g in m.L.get("gente", []):
		if g.id == id:
			return g
	return {}

func _tile(p: Vector2) -> String:
	var x := int(floor(p.x))
	var y := int(floor(p.y))
	if y < 0 or y >= m.L.rows.size() or x < 0 or x >= String(m.L.rows[y]).length():
		return ""
	return String(m.L.rows[y])[x]

func _en_pasto(p: Vector2) -> bool:
	if m.L.get("cueva", false):   # en las cuevas salen en cualquier parte
		return true
	return _tile(p) == "," and not _quemado(p)

## la hierba alta que se quemó en un combate ya no cruje ni esconde ánimas (hasta salir del mapa)
func _quemado(p: Vector2) -> bool:
	return terreno != null and terreno.quemados.has(Vector2i(int(floor(p.x)), int(floor(p.y))))

## centro del combate: la arena del gimnasio, o donde estás, sin salirse del mapa
func _centro_pasto() -> Vector2:
	var p := P.position / Main.T
	var w := float(m.L.w)
	var h := float(m.L.h)
	var mx := RX / Main.T.x
	var my := RY / Main.T.y
	var cx := w / 2.0 if w < mx * 2.0 + 1.0 else clampf(p.x, mx + 0.5, w - mx - 0.5)
	var cy := h / 2.0 if h < my * 2.0 + 1.0 else clampf(p.y, my + 0.5, h - my - 0.5)
	if m.L.get("grieta", false) or m.L.get("cueva", false):
		return _centro_abierto(p)
	return Vector2(cx, cy)

func _centro_combate() -> Vector2:
	var c = m.L.get("centro_combate")
	if c is Array:
		return Vector2(c[0], c[1])
	return _centro_pasto()

## Salidas: puertas (caminando hacia arriba), tapetes de los interiores (hacia abajo), entradas de
## cuevas y escaleras (al pisarlas) y los bordes del mapa, que llevan al mapa vecino.
func _revisar_salidas(p: Vector2) -> bool:
	if OS.get_environment("BOT") == "todos":   # el bot de fotos cambia de mapa por su cuenta
		return false
	var t := Vector2i(int(floor(p.x)), int(floor(p.y)))
	for s in m.L.get("salidas", []):
		if s.has("borde"):
			var fuera := false
			match String(s.borde):
				"n": fuera = p.y < 0.15 and ctl.dir.y < 0.0
				"s": fuera = p.y > m.L.h - 0.1 and ctl.dir.y > 0.0
				"w": fuera = p.x < 0.1 and ctl.dir.x < 0.0
				"e": fuera = p.x > m.L.w - 0.1 and ctl.dir.x > 0.0
			if fuera:
				_salir_borde(s, p)
				return true
			continue
		var st := Vector2i(int(s.tile[0]), int(s.tile[1]))
		if s.get("puerta", false):
			# la puerta es parte de la casa: se entra desde la casilla de abajo, caminando hacia ella
			var puerta := Vector2(st.x + 0.5, st.y + 1.15)
			if ctl.dir.y < -0.3 and p.distance_to(puerta) < 0.6:
				m.sfx("puerta", -8.0)
				cambiar_mapa(s.a, s.llegada)
				return true
			continue
		if t != st:
			continue
		if s.get("tapete", false) and ctl.dir.y <= 0.2:
			continue
		cambiar_mapa(s.a, s.llegada)
		return true
	return false

## disparadores del mapa (pisar un lugar): el rival que te alcanza, el ayudante que no te deja salir…
func _revisar_disparadores(p: Vector2) -> bool:
	var ds: Array = m.L.get("disparadores", [])
	var en := -1
	for i in ds.size():
		var t: Dictionary = ds[i]
		if p.x >= t.x and p.x < t.x + t.w and p.y >= t.y and p.y < t.y + t.h:
			en = i
			if i == _disp:
				return false
			if t.has("ifFlag") and not flags.get(t.ifFlag, false):
				continue
			if t.has("unlessFlag") and flags.get(t.unlessFlag, false):
				continue
			_disp = i
			Historia.disparador(self, t)
			return true
	_disp = en
	return false

## ¿atrapaste alguna vez esta especie?
func atrapada(k: String) -> bool:
	if flags.get("atrapado_" + k, false):
		return true
	for e in equipo + caja:
		if e.k == k:
			return true
	return false

## cuántas especies atrapaste (Códice)
func codice() -> int:
	var vistas := {}
	for k in flags:
		if String(k).begins_with("atrapado_"):
			vistas[String(k).substr(9)] = true
	for e in equipo + caja:
		vistas[e.k] = true
	return vistas.size()

## al salir por un borde: el mismo punto en el mapa vecino, corrido según el juego (d)
func _salir_borde(s: Dictionary, p: Vector2) -> void:
	var dest: Dictionary = Arte.json("res://datos/mapas/%s.json" % s.a)
	if dest.is_empty():
		return
	var d := float(s.get("d", 0))
	var w := float(dest.w)
	var h := float(dest.h)
	var ll := []
	match String(s.borde):
		"n": ll = [clampf(p.x + d, 0.5, w - 0.5), h - 0.5, "espalda"]
		"s": ll = [clampf(p.x + d, 0.5, w - 0.5), 0.6, "frente"]
		"w": ll = [w - 0.5, clampf(p.y + d, 0.6, h - 0.4), "izq"]
		"e": ll = [0.5, clampf(p.y + d, 0.6, h - 0.4), "lado"]
	cambiar_mapa(s.a, ll)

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
		if lejos > 0.3 and lejos <= float(g.entrenador.ve) + 0.5 and absf(rel.cross(dv)) < 0.6 and misma_altura(p, gp):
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
	var n := 0
	for i in 6:
		if flags.get("badge%d" % (i + 1), false):
			n += 1
	return n

## el objetivo actual, como en el juego (js/hud.js y js/chapter2.js)
func objetivo() -> String:
	var f := func(k): return flags.get(k, false)
	var lista := [
		[not f.call("got_starter"), "Ve al laboratorio de la Profesora Ceiba, al sur del pueblo."],
		[not f.call("badge1"), "Viaja al norte hasta Villa Musgo y gana la Medalla Raíz."],
		[not f.call("badge2"), "Cruza la Ruta 2 y el Bosque Susurro hasta Ciudad Roca. Gana la Medalla Peña."],
		[not f.call("vesper_done"), "Recorre la Ruta 3 y detén al Equipo Eclipse en la Cueva Eco."],
		[not f.call("badge3"), "Gana la Medalla Oleaje en el gimnasio de Puerto Marea."],
		[not f.call("chapter1_done"), "Alguien te espera al final del muelle de Puerto Marea."],
		[not f.call("badge4"), "Viaja al sur desde Puerto Marea por la Ruta 4 y gana la Medalla Ascua en Ciudad Brasa."],
		[not f.call("badge5"), "Cruza la volcánica Ruta 5 hasta Pico Céfiro y gana la Medalla Céfiro."],
		[not f.call("vesper2_done"), "Cruza el lago de la Ruta 6 y atraviesa la Gruta Umbral."],
		[not f.call("badge6"), "Gana la Medalla Aurora en Ciudad Aurora."],
		[not f.call("nyx_done"), "Sube a la Torre Eclipse y detén a Nyx."],
		[not f.call("trio_done"), "Busca a los tres guardianes legendarios de la región."],
		[not f.call("leg_albora"), "Algo ha despertado en Pueblo Alba..."],
	]
	for o in lista:
		if o[0]:
			return o[1]
	return "Completa el Códice Ánima."

func _boton(b: String) -> void:
	if (b == "a" or b == "b") and m.ui.dlg_on:
		m.ui.avanzar(b == "b")
		return
	if b == "a":
		b = "hablar"
	if estado == "mundo" and fauna and fauna.hay():   # sigilo, esfera y cebo en el mapa
		if b == "sigilo":
			sigilo = not sigilo
			m.sfx("blip", -10.0)
			return
		if b == "esfera_campo" and not apuntando_campo() and _esfera() != "":
			_tiro.carga = 0.0
			return
		if b == "esfera_campo_fin" and _tiro.carga >= 0.0:
			_lanzar_campo(false)
			return
		if b == "cebo" and not apuntando_campo() and _cebos() > 0:
			_lanzar_campo(true)
			return
	if estado == "combate" and b == "atrapar" and activo and not _atrapando and _salvaje_ahora:
		_atrapar()
		return
	if estado == "combate" and activo and _captura:
		if b == "volver":
			_salir_captura()
		elif b == "lanzar" and _cap.carga < 0.0 and _cap.stun <= 0.0 and _cap.cd <= 0.0 and not _cap.vuelo:
			_cap.carga = 0.0
		elif b == "lanzar_fin" and _cap.carga >= 0.0:
			_lanzar_arco()
		return
	if estado == "combate" and activo and not _atrapando:
		if b == "arte":
			_arte(yo, ri)
			return
		if b == "duo":
			_invocar_duo()
			return
		if b == "huir":
			_huir()
			return
		if b.ends_with("_fin"):   # soltaste el ataque: sale, más fuerte si lo cargaste
			if not _chg.is_empty() and b == "atq%d_fin" % _chg.i:
				_soltar_carga()
			return
		# mantener apretado carga el ataque (hasta ×1,6); el jugador automático ataca al tiro
		if b.begins_with("atq") and _con_carga:
			var i := int(b.substr(3))
			if i < yo.movs.size() and _chg.is_empty():
				if yo.movs[i].cd > 0.0 or yo.busy > 0.0 or yo.esq > 0.0:
					return
				_chg = {"i": i, "t": 0.0, "snd": false}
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

## hablar con tu ánima (js/story.js partnerTalk): lo que hace depende de su vida, el vínculo y la hora
func _hablar_compa() -> void:
	var e: Dictionary = equipo[0]
	var n: String = ANIMA[e.k][0] if ANIMA.has(e.k) else String(e.k)
	var mx := 26 + int(e.nivel) * 3
	var bond := int(e.get("vinculo", 70))
	var lineas: Array
	var globo := ""
	if int(e.hp) >= 0 and int(e.hp) < mx * 0.3:
		lineas = ["%s parece agotado. Deberías llevarlo a un Centro Ánima." % n]
		globo = "…"
	elif bond >= 150:
		lineas = ["%s te mira con muchísimo cariño." % n, "¡%s da saltitos de alegría a tu alrededor!" % n, "%s se frota contra tu pierna." % n]
		globo = "♥"
	elif bond >= 110:
		lineas = ["%s está muy contento de ir contigo." % n, "%s tararea una melodía alegre." % n]
		globo = "♪"
	elif not Reloj.de_dia():
		lineas = ["%s mira las estrellas con curiosidad." % n, "%s bosteza. Parece que tiene sueño." % n]
		globo = "z"
	else:
		lineas = ["%s te mira con atención." % n, "%s olfatea el aire con curiosidad." % n, "%s parece listo para la aventura." % n]
	comp.face_to(P.position)
	P.face_to(comp.position)
	if globo != "":
		comp.show_emote(globo, 1.6)
	# un saltito de alegría
	var tw: Tween = m.create_tween()
	tw.tween_property(comp, "hop", 6.0, 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_property(comp, "hop", 0.0, 0.16).set_ease(Tween.EASE_IN)
	m.sfx("aparece", -12.0)
	await m.ui.say("", lineas[randi() % lineas.size()])

## guarda los datos del que pelea en su lugar del equipo
## vínculo (0-255, empieza en 70): sube al ganar, al subir de nivel y al caminar juntos
func sumar_vinculo(e: Dictionary, n: int) -> void:
	e["vinculo"] = clampi(int(e.get("vinculo", 70)) + n, 0, 255)

var _pasos := 0.0
func guardar_lider() -> void:
	var e: Dictionary = equipo[0] if not equipo.is_empty() else {}
	e.merge({"k": inicial, "nivel": nivel_yo, "exp": exp_yo, "hp": _hp_yo}, true)   # guarda también amuleto, estilo y vínculo
	if equipo.is_empty():
		equipo.append(e)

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
	if _tras_menu.begins_with("viajar:"):   # mapa de la región: viaje en carruaje
		var dest := _tras_menu.substr(7)
		_tras_menu = ""
		_set_estado("dialogo")
		var nom: String = Arte.json("res://datos/mapas/%s.json" % dest).get("nombre", dest)
		var r: int = await m.ui.preguntar("", "¿Viajar a %s en el Carruaje Ánima?" % nom, ["Viajar", "Ahora no"])
		await m.ui.close_dialog()
		if r == 0:
			m.sfx("aparece", -6.0)
			cambiar_mapa(dest, Region.llegada(dest), nom)
		else:
			_set_estado("mundo")
		return
	if _tras_menu != "":   # algo elegido en el menú que pasa en el mundo (salir de la grieta)
		var que := _tras_menu
		_tras_menu = ""
		_set_estado("dialogo")
		await m.ui.say("", que)
		await m.ui.close_dialog()
		await salir_grieta("")

# ---------------------------------------------------------------- mundo
func _process(dt: float) -> void:
	if m == null:
		return
	match estado:
		"mundo":
			_caminar(dt)
			Reloj.avanzar(dt)
			if rutinas:
				rutinas.tick(dt)
			if vida:
				vida.tick(dt)
			if terreno:
				terreno.tick(dt, [])
			if fauna and estado == "mundo":
				fauna.tick(dt)
				_tick_campo(dt)
			_hora_t -= dt
			if _hora_t <= 0.0:
				_hora_t = 1.0
				aplicar_hora()
			_marcas_t -= dt
			if _marcas_t <= 0.0:
				_marcas_t = 1.0
				marcas()
			_guardar_t += dt
			if _guardar_t > 20.0:
				guardar()
		"combate", "trans":
			if estado == "combate":
				_combate(dt)
			if activo or _entrando:   # el combate es en el mapa: el mundo sigue vivo alrededor
				Reloj.avanzar(dt)
				if rutinas:
					rutinas.tick(dt)
				if vida:
					vida.tick(dt)
	_seguir(dt)
	if _farol and P:
		_farol.position = m.mundo.to3(P.position) + Vector3(0, 1.6, 0.3)
	if ctl:
		ctl.modo = "mundo" if estado == "mundo" else ((("captura" if _captura else "combate")) if estado == "combate" and activo else "nada")
		if m.ui.dlg_on and not ctl.modo in ["combate", "captura"]:
			ctl.modo = "dialogo"
		if m.ui.fade_a > 0.5 and estado != "combate":   # tapado (cambio de mapa): sin botones encima del negro
			ctl.modo = "nada"

## ¿se puede pisar? Casillas del juego (datos/mapas: «libres»), obstáculos, gente y bordes con salida.
## El bordillo («=») solo se salta hacia abajo.
func _libre(p: Vector2, bajando := false) -> bool:
	var libres: String = m.L.get("libres", ".:f")
	for dx in [-0.22, 0.22]:
		var q := p + Vector2(dx, 0)
		var x := int(floor(q.x))
		var y := int(floor(q.y))
		if y < 0 or y >= m.L.rows.size() or x < 0 or x >= String(m.L.rows[y]).length():
			if not _hay_borde(q):
				return false
			continue
		var ch := String(m.L.rows[y])[x]
		if ch == "=":
			if not bajando:
				return false
		elif not libres.contains(ch) and not m.quitados.has("%d,%d" % [x, y]):
			return false
		for o in m._obst:
			if q.x > o[1] and q.x < o[3] and q.y > o[2] and q.y < o[4]:
				return false
	# la gente no se atraviesa (tampoco la que va de paso)
	if vida and vida.bloquea(p):
		return false
	for g in m.L.get("gente", []):
		var a: Actor = m.A.get(g.id)
		if a and not a.faded and a.visible and (a.position / Main.T - p).length() < float(g.get("radio", 0.5)):
			return false
	return true

func _hay_borde(q: Vector2) -> bool:
	var lado := "n" if q.y < 0 else ("s" if q.y >= m.L.h else ("w" if q.x < 0 else "e"))
	for s in m.L.get("salidas", []):
		if s.get("borde", "") == lado:
			return true
	return false

## salto del escalón: un arco corto hacia abajo, polvo al caer; tu ánima salta detrás
## en las terrazas no se trepa por los costados de una subida ni por un borde (solo por la subida)
func _no_trepa(a: Vector2, b: Vector2) -> bool:
	return m.mundo.alt(b.x, b.y) - m.mundo.alt(a.x, a.y) < 0.12

## el combate nunca queda partido por un desnivel: la zona se arma dentro de una sola terraza
## (la tuya; si no cabe, la de abajo, a la que se baja saltando; si tampoco, la de arriba)
func _en_terraza(c: Vector2, p: Vector2) -> Vector2:
	if not m.mundo.terrazas():
		return c
	var bordes: Array = [-INF]
	for l in m.mundo._lineas:
		bordes.append(float(l[0]) + 0.75)   # donde está la pared de cada escalón
	bordes.append(INF)
	bordes.sort()
	var ry := RY / Main.T.y + 0.15
	var my := RY / Main.T.y
	var yo := 0
	for i in bordes.size() - 1:
		if p.y >= bordes[i] and p.y < bordes[i + 1]:
			yo = i
	for i in [yo, yo + 1, yo - 1]:
		if i < 0 or i >= bordes.size() - 1:
			continue
		var lo: float = maxf(float(bordes[i]) + 0.15 + ry, my + 0.5)
		var hi: float = minf(float(bordes[i + 1]) - 0.15 - ry, float(m.L.h) - my - 0.5)
		if lo <= hi:
			return Vector2(c.x, clampf(c.y, lo, hi))
	return c

## misma terraza (los entrenadores no te ven ni te alcanzan a través de un desnivel)
func misma_altura(a: Vector2, b: Vector2) -> bool:
	return absf(m.mundo.alt(a.x, a.y) - m.mundo.alt(b.x, b.y)) < 0.1

func _saltar_escalon(p: Vector2, fila: float) -> void:
	var llega := Vector2(p.x, fila + 1.55)
	if not _libre(llega):
		return
	_set_estado("trans")
	ctl.dir = Vector2.ZERO
	P.face("frente")
	P.play("caminar", false, 12.0)
	m.sfx("esquivar", -12.0)
	# un salto en arco que baja de verdad el desnivel: la altura la lleva el salto, no el terreno
	var desde := P.position
	var a0: float = m.mundo.alt(p.x, p.y)
	var a1: float = m.mundo.alt(llega.x, llega.y)
	var px_u: float = Main.T.x * cos(deg_to_rad(m.mundo.pitch))   # px de «hop» por unidad 3D de altura
	P.sin_suavizar = true
	var tw: Tween = m.create_tween()
	tw.tween_method(func(t: float):
		P.position = desde.lerp(llega * Main.T, t)
		var q := P.position / Main.T
		var yv := lerpf(a0, a1, t) + 4.0 * 0.3 * t * (1.0 - t)
		P.hop = maxf(0.0, (yv - m.mundo.alt(q.x, q.y)) * px_u), 0.0, 1.0, 0.46)
	await tw.finished
	P.hop = 0.0
	P.sin_suavizar = false
	m.sfx("pasto", -12.0)
	P.estira = Vector2(1.12, 0.88)
	m.create_tween().tween_property(P, "estira", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in 6:
		m.fx.p_add(P.position + Vector2(rng.randf_range(-10, 10), -2), Vector2(rng.randf_range(-30, 30), rng.randf_range(-24, -8)), 0.45, Color("#c8b088"), 1.8, 60, "")
	if comp and comp.visible:   # tu ánima salta detrás
		var cq := comp.position
		var ct: Tween = m.create_tween()
		ct.tween_property(comp, "position", Vector2(cq.x, (fila + 1.2) * Main.T.y) if cq.y < fila * Main.T.y else cq, 0.4)
		var ch: Tween = m.create_tween()
		ch.tween_property(comp, "hop", 12.0, 0.18).set_ease(Tween.EASE_OUT)
		ch.tween_property(comp, "hop", 0.0, 0.22).set_ease(Tween.EASE_IN)
	_rastro.clear()
	_set_estado("mundo")

func _caminar(dt: float) -> void:
	var d := ctl.dir
	if d.length() > 0.05:
		var p := P.position / Main.T
		var corre: bool = ctl.corriendo
		var v := d * VEL_MUNDO * (1.7 if corre else (0.55 if sigilo else 1.0)) * dt
		if apuntando_campo():
			v *= 0.0   # quieto mientras apuntas
		var nx := p + Vector2(v.x, 0)
		var atascado := not _libre(p, true)
		if (atascado or _libre(nx)) and _no_trepa(p, nx):
			p = nx
		var ny := p + Vector2(0, v.y)
		# escalón de tierra: caminando hacia abajo contra él, saltas al otro lado
		if v.y > 0.0 and d.y > 0.5 and _tile(ny + Vector2(0, 0.25)) == "=" and _tile(p) != "=":
			_saltar_escalon(p, floorf(ny.y + 0.25))
			return
		if (atascado or _libre(ny, v.y > 0.0)) and _no_trepa(p, ny):
			p = ny
		var antes := P.position / Main.T
		P.position = p * Main.T
		_pasos += antes.distance_to(p)
		if _pasos >= 64.0:   # cada 64 casillas caminadas juntas, +1 de vínculo
			_pasos -= 64.0
			for e in equipo:
				sumar_vinculo(e, 1)
		if _revisar_salidas(p):
			return
		if _revisar_disparadores(p):
			return
		if _tile(p) == "," and not m.L.get("cueva", false) and not _quemado(p):   # el pasto alto cruje y suelta hojitas (como el original)
			_cruje += (p - antes).length()
			if _cruje > 0.9:
				_cruje = 0.0
				m.sfx("pasto", -16.0 + rng.randf_range(-2, 2))
				for i in 3:
					m.fx.p_add(P.position + Vector2(rng.randf_range(-8, 8), -4), Vector2(rng.randf_range(-20, 20), rng.randf_range(-34, -16)), 0.5, Color("#6fc24a").lerp(Color("#b6e06a"), rng.randf()), 1.6, 90, "")
		if _en_pasto(p) and not m.L.get("salvajes", []).is_empty():
			_paso += (p - antes).length()
			if _paso > 1.0:
				_paso = 0.0
				# con ánimas visibles en el mapa salen la mitad al azar (como el original); el sigilo, aún menos
				var tasa := float(m.L.get("tasa", 0.1)) * (1.6 if m.L.get("cueva", false) else 2.2)
				if fauna and fauna.hay():
					tasa *= 0.5
				if sigilo:
					tasa *= 0.4
				if rng.randf() < tasa and not _repelente():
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

## Repelente: mientras dura, no salen ánimas salvajes (se cuenta en pasos)
var repelente_pasos := 0
func _repelente() -> bool:
	if repelente_pasos > 0:
		repelente_pasos -= 1
		return true
	return false

var _comp_quieto := 0.0

func _seguir(dt: float) -> void:
	if estado == "combate" or comp == null or _entrando:
		return
	# el rastro se guarda por distancia (no por cuadros): así sigue igual de cerca a 30 o a 60 FPS
	if _rastro.is_empty() or ((P.position - _rastro[-1]) / Main.T).length() > 0.08:
		_rastro.append(P.position)
		if _rastro.size() > 60:
			_rastro.pop_front()
	var meta: Vector2 = _rastro[0]
	var acum := 0.0
	var tam := clampf(comp.tam, 1.0, 1.8)   # las ánimas evolucionadas, más grandes, guardan más distancia
	for i in range(_rastro.size() - 1, 0, -1):
		acum += ((_rastro[i] - _rastro[i - 1]) / Main.T).length()
		if acum >= 1.35 * tam:   # un poco más de una casilla atrás: no se pega a tus piernas
			meta = _rastro[i - 1]
			break
	# Antes se detenía y arrancaba varias veces por segundo (cada arranque volvía al primer cuadro
	# de la caminata y parecía deslizarse). Ahora avanza parejo y solo se para si lleva un rato quieta.
	# nunca encima del jugador: si se juntan (das la vuelta, chocas con ella), se corre a un lado
	var sep := (comp.position - P.position) / Main.T
	if sep.length() < tam:
		var n := sep.normalized() if sep.length() > 0.05 else Vector2(0.7, -0.7)
		comp.position = comp.position.move_toward(P.position + n * tam * Main.T, 90.0 * dt)
	# quieto, justo detrás del jugador (al norte) o delante (al sur), un dibujo tapaba al otro: se corre
	# a un costado. También mientras hablas o estás en un menú (antes solo caminando), y con más margen
	# delante, porque las ánimas grandes tapaban al jugador entero.
	if ctl and (ctl.dir.length() < 0.05 or estado != "mundo") and sep.y < 1.4 * tam and sep.y > -1.9 and absf(sep.x) < 0.8 * tam:
		var lado := signf(sep.x) if absf(sep.x) > 0.05 else 1.0
		var hacia: Vector2 = P.position + Vector2(lado * 0.95 * tam, clampf(sep.y, -0.6, 0.0)) * Main.T
		if _libre(hacia / Main.T):
			comp.position = comp.position.move_toward(hacia, 55.0 * dt)
			if comp.action == "reposo":
				comp.view = "lado" if lado < 0 else "izq"
			_rastro.clear()
			_rastro.append(comp.position)
			return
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
	var mejor := {}
	var md := 99.0
	for g in m.L.get("gente", []):
		var a: Actor = m.A.get(g.id)
		if a and not a.faded and a.visible:
			var dd := p.distance_to(a.position / Main.T)
			if dd < 1.5 and dd < md:
				md = dd
				mejor = {"tipo": "persona", "g": g, "a": a}
	if not mejor.is_empty():
		return mejor
	if vida:   # alguien que va de paso
		var w := vida.de_paso_cerca(p)
		if not w.is_empty():
			return {"tipo": "paseante", "w": w}
	# tu ánima compañera (como en el original: «¡Habla con ella de vez en cuando!»)
	if comp and comp.visible and not comp.faded and not equipo.is_empty() and p.distance_to(comp.position / Main.T) < 1.3:
		return {"tipo": "compa"}
	var pozo = m.L.get("pozo")
	if pozo != null and p.distance_to(Vector2(pozo[0], pozo[1])) < 1.6:
		return {"tipo": "pozo"}
	for o in m.L.get("objetos", []):
		if not flags.get(o.flag, false) and p.distance_to(Vector2(o.x, o.y)) < 1.0:
			return {"tipo": "objeto", "o": o}
	for c in m.L.get("carteles", []):
		if p.distance_to(Vector2(c.x, c.y)) < 1.1:
			return {"tipo": "cartel", "texto": c.texto}
	# lo que hay en la casilla de enfrente (PC, curandera, obstáculos que se quitan)
	var frente: Vector2 = p + ({"frente": Vector2(0, 0.8), "espalda": Vector2(0, -0.8), "lado": Vector2(0.8, 0), "izq": Vector2(-0.8, 0)} as Dictionary).get(P.view, Vector2.ZERO)
	var ch := _tile(frente)
	var tk := "%d,%d" % [int(floor(frente.x)), int(floor(frente.y))]
	if ch == "p":
		return {"tipo": "pc"}
	if ch in ["U", "V", "¥"] and not m.quitados.has(tk):
		return {"tipo": "obstaculo", "ch": ch, "tile": tk}
	if ch == "Ψ":
		return {"tipo": "grieta"}
	if ch == "Y":
		return {"tipo": "tablon"}
	for n in Recoleccion.nodos(mapa):
		if frente.distance_to(Vector2(n[0] + 0.5, n[1] + 0.5)) < 0.8 or p.distance_to(Vector2(n[0] + 0.5, n[1] + 0.5)) < 0.7:
			return {"tipo": "recoger", "n": n}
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
			if rutinas:
				rutinas.parar(g.id, true)
			a.face_to(P.position)
			P.face_to(a.position)
			if g.has("entrenador") and not flags.get(g.entrenador.flag, false):
				await _pelea_entrenador(g, a)
				return
			var mision: bool = await Misiones.hablar(self, g)
			if mision:
				marcas()
			elif g.has("entrenador"):
				await m.ui.say(g.nombre, g.entrenador.despues)
			elif g.has("guion"):
				var sigue: bool = await Historia.guion(self, g, a)
				if not sigue:   # el guion ya cambió de estado (combate, otro mapa)
					return
			elif g.has("dice") or Rutinas.tiene(g):
				var d: Array = rutinas.lineas(g) if rutinas else g.dice
				if d.is_empty():
					d = g.get("dice", ["…"])
				_hablando += 1
				await m.ui.say(g.nombre, d[_hablando % d.size()])
			if rutinas:
				rutinas.parar(g.id, false)
			if anda and is_instance_valid(a):
				_reanudar(g, a)
		"paseante":
			await vida.hablar_de_paso(c.w)
		"compa":
			await _hablar_compa()
		"pozo":
			await m.ui.say("", "Bebes agua fresca del pozo. Todo tu equipo recupera su energía.")
			curar_equipo()
		"objeto":
			var o: Dictionary = c.o
			flags[o.flag] = true
			dar(o.item, int(o.n))
			if _objetos.has(o.flag):
				m.fx3._fin(_objetos[o.flag])
				_objetos.erase(o.flag)
			m.sfx("aparece", -8.0)
			await m.ui.say("", "¡Encontraste %s × %d! Lo guardas en la mochila." % [nombre_objeto(o.item), int(o.n)])
			guardar()
		"cartel":
			await m.ui.say("", c.texto)
		"pc":
			await Historia.pc(self)
		"obstaculo":
			await Historia.obstaculo(self, c)
		"grieta":
			await Historia.grieta(self)
		"tablon":
			await Misiones.tablon(self)
		"recoger":
			await Recoleccion.recoger(self, c.n)
	if estado == "dialogo":
		await m.ui.close_dialog()
		_set_estado("mundo")

## todo el equipo con la vida llena
## pone las marcas de misión (! y ?) sobre la gente del mapa
func marcas() -> void:
	for g in m.L.get("gente", []):
		var a: Actor = m.A.get(g.id)
		if a:
			a.marca = Misiones.marca(self, g.id)

func curar_equipo() -> void:
	_hp_yo = -1
	for e in equipo:
		e.hp = -1
	if comp:
		comp.flash = 1.0
		m.fx3.liberar(comp)
	m.sfx("aparece", -8.0)

func dar(item: String, n := 1) -> void:
	mochila[item] = int(mochila.get(item, 0)) + n

## habilidades de campo (Cortar, Romper, Nadar, Iluminar): medalla y un ánima del tipo en el equipo
static var _campo := {}
func puede_campo(k: String) -> bool:
	if _campo.is_empty():
		_campo = _js("field_skills")
	var c: Dictionary = _tiro.get(k, {})
	if c.is_empty() or medallas() <= int(c.badge):
		return false
	for e in equipo:
		for t in ANIMA.get(e.k, ["", []])[1]:
			if t in c.types:
				return true
	return false

## quita un obstáculo (arbusto, roca) para siempre
func quitar(tile: String) -> void:
	flags["quitado:%s:%s" % [mapa, tile]] = true
	m.quitados[tile] = true
	m._obst = []
	m._armar_obst()
	var n = m.mundo.quitables.get(tile)
	if n:
		var tw: Tween = n.create_tween()
		tw.tween_property(n, "scale", Vector3(1.3, 0.05, 1.3), 0.35)
		tw.tween_callback(func(): n.visible = false)
	m.sfx("golpe", -6.0)
	guardar()

## después de algo que cambia quién está (ganar una medalla): aparece o se va la gente que depende de eso
func _armar_gente_de_nuevo() -> void:
	for g in m.L.get("gente", []):
		var a: Actor = m.A.get(g.id)
		if a:
			var ver := _visible(g)
			a.faded = not ver
			a.visible = ver
	if rutinas:
		rutinas.armar()

static var _items := {}
static func nombre_objeto(k: String) -> String:
	if _items.is_empty():
		_items = _js("items")
	return String(_items.get(k, {}).get("name", k))

func _reanudar(g: Dictionary, a: Actor) -> void:
	await m.wait(1.5)
	var pts: Array = []
	for q in g.ruta:
		pts.append(Vector2(q[0], q[1]))
	m._wander(a, pts, float(g.get("vel", 36)))

## luz del día, clima y reloj de la esquina (se llama cada segundo en el mundo y al cambiar de estado)
func aplicar_hora() -> void:
	var lz := Reloj.luz()
	var w := Reloj.clima_en(m.L)
	var afuera: bool = not (m.L.get("interior", false) or m.L.get("cueva", false) or m.L.get("grieta", false))
	m.mundo.hora(lz.a, lz.tinte, w)
	m.ui.lluvia = (150 if w == "tormenta" else 90) if afuera and Reloj.es_lluvia(w) else 0
	m.ui.tormenta = w == "tormenta"
	var tn: Color = lz.tinte
	m.ui.tinte = Color(tn.r, tn.g, tn.b, tn.a * 0.35) if afuera else Color(0, 0, 0, 0)
	m.ui.reloj = "%s %s" % [Reloj.icono(w) if afuera else "☼" if Reloj.de_dia() else "☾", Reloj.texto()] if estado == "mundo" else ""

## ánimas que salen aquí ahora: algunas solo de noche, de día o con lluvia
func salvajes_ahora() -> Array:
	var dia := Reloj.de_dia()
	var w := Reloj.clima_en(m.L)
	var out: Array = []
	for s in m.L.get("salvajes", []):
		var c: String = s[4] if s.size() > 4 else ""
		if c == "noche" and dia or c == "dia" and not dia or c == "lluvia" and not Reloj.es_lluvia(w):
			continue
		out.append(s)
	return out

## una de las ánimas que se ven en la hierba te tocó (o la asustaste con una esfera): combate
func salvaje_visible(k: String, nv: int, alfa: bool) -> void:
	if estado != "mundo" or equipo.is_empty():
		return
	_salvaje_ahora = true
	_g_rival = {}
	_cola = []
	_alfa = alfa
	await combate(k, nv, _centro_pasto(), null)

## lo mismo, sabiendo dónde estaba el ánima (así salta a la zona desde ahí)
func salvaje_desde(k: String, nv: int, alfa: bool, p_px: Vector2) -> void:
	if estado != "mundo" or equipo.is_empty():
		return
	_salvaje_pos = p_px
	await salvaje_visible(k, nv, alfa)

func apuntando_campo() -> bool:
	return not _tiro.is_empty() and (_tiro.carga >= 0.0 or _tiro.vuelo)

func _cebos() -> int:
	return int(mochila.get("baya_dulce", 0))

## mantén «Esfera» en el mapa: la marca va hacia la criatura más cercana (o hacia donde miras) y la
## distancia va y viene; al soltar, la esfera cae ahí. Si no te vio, ¡captura por sorpresa!
func _tick_campo(dt: float) -> void:
	ctl.fauna = fauna.hay() and not equipo.is_empty()
	ctl.sigilo = sigilo
	if not fauna.hay() and sigilo:
		sigilo = false
	P.estira = P.estira.lerp(Vector2(1.06, 0.84) if sigilo else Vector2.ONE, minf(1.0, dt * 12.0))   # agachado
	ctl.esferas = _contar_esferas()
	ctl.cebos = _cebos()
	if _tiro.carga < 0.0:
		if _tiro.mira and is_instance_valid(_tiro.mira):
			_tiro.mira.visible = false
		return
	_tiro.carga += dt
	var q := _mira_campo()
	if _tiro.mira == null or not is_instance_valid(_tiro.mira):
		_tiro.mira = _nueva_mira()
	_tiro.mira.visible = true
	_tiro.mira.position = m.mundo.to3(q, 0.0) + Vector3(0, 0.05, 0)
	var sobre := not fauna.en(q, 0.7).is_empty()
	(_tiro.mira.material_override as StandardMaterial3D).albedo_color = Color(1, 0.9, 0.3, 0.95) if sobre else Color(1, 1, 1, 0.75)
	_tiro.mira.scale = Vector3.ONE * (0.5 + 0.05 * sin(Time.get_ticks_msec() * 0.012))
	P.face_to(q)

func _mira_campo() -> Vector2:
	var dir := Vector2(0, 1)
	match P.view:
		"lado": dir = Vector2(1, 0)
		"izq": dir = Vector2(-1, 0)
		"espalda": dir = Vector2(0, -1)
	var c := fauna.cercana(P.position, 7.0)
	if not c.is_empty():
		dir = ((c.a.position - P.position) / Main.T).normalized()
	var k := pingpong(_tiro.carga * 0.8, 1.0)
	return P.position + dir * (1.2 + k * 5.0) * Main.T

func _lanzar_campo(cebo: bool) -> void:
	var q: Vector2 = _mira_campo() if not cebo else P.position + {"lado": Vector2(3, 0), "izq": Vector2(-3, 0), "espalda": Vector2(0, -3)}.get(P.view, Vector2(0, 3)) * Main.T
	_tiro.carga = -1.0
	if _tiro.mira and is_instance_valid(_tiro.mira):
		_tiro.mira.visible = false
	var bola := "baya_dulce" if cebo else _esfera()
	if bola == "" or int(mochila.get(bola, 0)) <= 0:
		return
	_tiro.vuelo = true
	mochila[bola] = int(mochila[bola]) - 1
	P.face_to(q)
	m.sfx("lanzar", -6.0)
	var a3: Vector3 = m.fx3.pies(P) + Vector3(0, 1.0, 0)
	var b3: Vector3 = m.mundo.to3(q, 0.0) + Vector3(0, 0.25, 0)
	var dist: float = ((q - P.position) / Main.T).length()
	var dur := 0.3 + dist * 0.05
	var n = m.fx3._bill("fx_glow", Color(1.0, 0.45, 0.65, 1) if cebo else Color(1, 0.35, 0.3, 1), 0.5)
	m.fx3.add_child(n)
	var t := 0.0
	while t < dur and is_inside_tree():
		t += get_process_delta_time()
		var k := clampf(t / dur, 0.0, 1.0)
		n.position = a3.lerp(b3, k) + Vector3(0, sin(k * PI) * (0.7 + dist * 0.3), 0)
		await Engine.get_main_loop().process_frame
	m.fx3._fin(n)
	_tiro.vuelo = false
	if estado != "mundo":
		return
	if cebo:
		if _tile(q / Main.T) == "~":
			m.fx.pop_text(q + Vector2(0, -20), "El cebo se hundió en el agua...", Color("#ffd0d0"))
			return
		fauna.poner_cebo(q)
		m.sfx("blip", -8.0)
		return
	var c := fauna.en(q, 0.85)
	if OS.get_environment("BOT") == "fauna":
		var cc := fauna.en(q, 9.0)
		print("campo: cayó en ", q / Main.T, " la más cercana a ", ((cc.a.position - q) / Main.T).length() if not cc.is_empty() else -1.0)
	if c.is_empty():
		m.fx.pop_text(q + Vector2(0, -20), "¡Fallaste!", Color("#ffd0d0"))
		m.sfx("blip", -10.0)
		return
	if not Fauna.sin_ver(c):   # ya te vio: la esfera rebota
		m.fx.pop_text(c.a.position + Vector2(0, -50), "¡Está alerta! La esfera rebota.", Color("#ffd0d0"))
		m.sfx("golpe", -10.0)
		if c.brava:
			fauna._pelear(c)
		else:
			c.est = "huye"
			c.meta = c.a.position / Main.T + Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-1.5, 1.5))
		return
	await _sorpresa(c, bola)

func _sorpresa(c: Dictionary, bola: String) -> void:
	_set_estado("trans")
	c.atrapada = true
	var a: Actor = c.a
	var notas := ["¡Por sorpresa!"]
	var bonus := 1.6
	if c.est == "come":
		bonus *= 1.3
		notas.append("Distraído comiendo")
	if sigilo:
		bonus *= 1.2
		notas.append("Sigilo")
	var mult := float(_dato_obj(bola).get("ball", 1.0))
	var tp: Array = Menu.ESP.get(c.k, {}).get("tipos", [])
	if bola == "esfera_nocturna" and not Reloj.de_dia():
		mult = 2.5
		notas.append("¡Nocturna eficaz!")
	elif bola == "esfera_red" and ("agua" in tp or "bicho" in tp):
		mult = 2.5
		notas.append("¡Red eficaz!")
	elif bola == "esfera_rapida":
		mult = 3.0
		notas.append("¡Rápida eficaz!")
	elif bola == "esfera_pesada" and "roca" in tp:
		mult = 2.5
		notas.append("¡Pesada eficaz!")
	if c.alfa:
		bonus *= 0.6
		notas.append("Alfa: se resiste")
	var tasa := float(Menu.ESP.get(c.k, {}).get("catch", 120))
	var p := 1.0 if mult >= 100.0 else clampf(tasa * mult * bonus / 3.0 / 255.0, 0.01, 1.0)
	if OS.get_environment("BOT") != "":
		print("sorpresa: ", c.k, " p=%.2f" % p, " ", notas)
	for i in notas.size():
		m.fx.pop_text(a.position + Vector2(0, -50 - i * 18), notas[i], Color("#fff080"))
	var esfera = m.fx3._bill("fx_glow", Color(1, 0.35, 0.3, 1), 0.6)
	m.fx3.add_child(esfera)
	esfera.position = m.fx3.pies(a) + Vector3(0, 0.3, 0)
	m.fx3.glow(esfera.position, Color(1, 1, 1, 1), 1.0, 0.2, 1.4)
	m.sfx("aparece", -5.0)
	a.play("reposo")
	var tw: Tween = m.create_tween()
	tw.tween_property(a, "appear", 0.0, 0.25)
	var ok := true
	var sacudidas := 0
	for i in 3:
		await m.wait(0.7)
		if rng.randf() < pow(p, 1.0 / 3.0):
			sacudidas += 1
			var tw2: Tween = m.create_tween()
			tw2.tween_property(esfera, "position:x", esfera.position.x + 0.15, 0.08)
			tw2.tween_property(esfera, "position:x", esfera.position.x - 0.15, 0.12)
			tw2.tween_property(esfera, "position:x", esfera.position.x, 0.08)
			m.sfx("blip", -8.0)
		else:
			ok = false
			break
	m.fx3._fin(esfera)
	if not ok:
		m.fx3.glow(m.fx3.pies(a) + Vector3(0, 0.6, 0), Color(1, 1, 1, 1), 1.0, 0.15, 1.4)
		m.create_tween().tween_property(a, "appear", 1.0, 0.2)
		c.atrapada = false
		m.ui.show_big(["¡Se escapó!", "¡Casi!", "¡Por poco!"][sacudidas], Color("#ffb0a0"), 1.0)
		_set_estado("mundo")
		if c.brava:   # enojada: te ataca
			fauna._pelear(c)
		else:
			c.est = "huye"
			c.meta = a.position / Main.T + (a.position - P.position).normalized() * 3.0
		return
	fauna.quitar(c)
	var nombre: String = String(ANIMA[c.k][0]) + (" alfa" if c.alfa else "")
	var nueva := {"k": c.k, "nivel": c.nv, "exp": 0, "hp": -1}
	if c.alfa:
		nueva.alfa = true
	flags["atrapado_" + c.k] = true
	vistos[c.k] = true
	stats["stealth_catch"] = int(stats.get("stealth_catch", 0)) + 1
	var a_caja := equipo.size() >= MAX_EQUIPO
	if a_caja:
		caja.append(nueva)
	else:
		equipo.append(nueva)
	m.play_music("victoria")
	P.face("frente")
	P.play("animar", false, 4.0)
	_set_estado("dialogo")
	await m.ui.say("", "¡Capturaste a %s sin luchar!" % nombre)
	await m.ui.say("", ("%s se guardó en la PC de los Centros Ánima." if a_caja else "%s se une a tu equipo.") % nombre)
	await m.ui.close_dialog()
	P.play("reposo")
	m.play_music(m.L.get("musica", "pueblo"))
	_set_estado("mundo")

func _salvaje() -> void:
	var lista: Array = salvajes_ahora()
	_g_rival = {}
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
	var nv := rng.randi_range(int(elegido[1]), int(elegido[2]))
	# a veces sale un alfa: más fuerte y más grande (en las grietas, mucho más a menudo)
	_alfa = rng.randf() < (0.2 if m.L.get("grieta", false) else 0.06)
	if _alfa:
		nv = mini(100, int(elegido[2]) + 6)
	await combate(elegido[0], nv, _centro_pasto(), null)   # vuelve al empezar la pelea   # vuelve al empezar la pelea

# ---------------------------------------------------------------- combate
var yo := {}
var ri := {}
var _hp_yo := -1              # vida que le queda a tu ánima entre combates (-1 = llena)
var _entrenador: Actor = null
var _rival_actor: Actor = null
var _cx := Vector2.ZERO       # centro del anillo (px)
const RX := 182.0   # media anchura de la arena (rectangular, pedido de Alejandro; antes un óvalo 204 × 74)
const RY := 64.0

## los 4 ataques de una especie (los de siempre, o los que eligió en la Constelación)
func movs_de(k: String) -> Array:
	if ataques.has(k):
		return ataques[k].slice(0, MAX_ATQ)
	return ANIMA[k][2].slice(0, MAX_ATQ) if ANIMA.has(k) else []

func _luchador(a: Actor, k: String, nivel: int, lado: String) -> Dictionary:
	var info: Array = ANIMA[k]
	var mx := 26 + nivel * 3
	var movs := []
	for mk in (movs_de(k) if lado == "izq" else movs_nivel(k, nivel)):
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

## la gente que quedó dentro del área del combate (p. ej. el que trota en la Ruta 1) se aparta
## mientras dura la pelea: antes quedaba encima de las ánimas
var _apartados: Array = []   # [actor, donde estaba (px)]
func _apartar_gente(centro: Vector2) -> void:
	var rx := RX / Main.T.x + 1.0
	var ry := RY / Main.T.y + 1.0
	for c in m.ysort.get_children():
		var a := c as Actor
		if a == null or not a.visible or a.faded or a == P or a == comp or a == _rival_actor or a == _entrenador:
			continue
		var d := a.position / Main.T - centro
		if absf(d.x) < rx and d.y > -ry - 0.5 and d.y < ry + 0.5:
			# sale caminando de la zona por el lado más cercano que quede en su misma terraza
			# (nunca trepa ni cruza un escalón)
			var aqui := a.position / Main.T
			var salidas := [
				[rx - d.x, Vector2(centro.x + rx + 0.9, aqui.y)],
				[rx + d.x, Vector2(centro.x - rx - 0.9, aqui.y)],
				[(ry + 0.5) - d.y, Vector2(aqui.x, centro.y + ry + 1.5)],
				[(ry + 0.5) + d.y, Vector2(aqui.x, centro.y - ry - 1.5)]]
			salidas.sort_custom(func(u, v): return u[0] < v[0])
			var fuera: Vector2 = salidas[0][1]
			for q in salidas:
				if misma_altura(aqui, q[1]):
					fuera = q[1]
					break
			_apartados.append([a, a.position])
			a.path = [fuera * Main.T]
			a.speed = 95.0
			a.run_action = "caminar"

## el centro del combate entre dos puntos (casillas), sin salirse del mapa
func _centro_entre(p1: Vector2, p2: Vector2) -> Vector2:
	var c := (p1 + p2) / 2.0
	var w := float(m.L.w)
	var h := float(m.L.h)
	var mx := RX / Main.T.x
	var my := RY / Main.T.y
	return Vector2(w / 2.0 if w < mx * 2.0 + 1.0 else clampf(c.x, mx + 0.5, w - mx - 0.5),
		h / 2.0 if h < my * 2.0 + 1.0 else clampf(c.y, my + 0.5, h - my - 0.5))

## distancia de la cámara: afuera, un poco más lejos que antes (20) para que el pueblo respire;
## adentro de las casas, igual de cerca
func _dist_mundo() -> float:
	return 20.0 if (m.L.get("interior", false) or m.L.get("cueva", false)) else 22.5

## manda a alguien a su puesto corriendo (en casillas)
func _a_puesto(a: Actor, q: Vector2, vel := 120.0) -> void:
	a.path = [q * Main.T]
	a.speed = vel
	a.run_action = "caminar"

var _entrando := false   # yendo a los puestos del combate (tu ánima no te sigue)
var _salvaje_pos := Vector2.INF   # dónde estaba el ánima salvaje que te tocó (px)

## El combate empieza ahí mismo, sin pantalla negra: se marca la zona, cada uno corre a su extremo
## y el resto del mundo sigue (la gente mira desde fuera, las ánimas salvajes huyen).
func combate(k: String, nivel: int, centro: Vector2, entrenador: Actor) -> void:
	_set_estado("trans")
	ctl.dir = Vector2.ZERO
	_entrenador = entrenador
	_pos_antes = [P.position, P.view, entrenador.position if entrenador else Vector2.ZERO]
	_arena_muros = m.L.get("cueva", false) or m.L.get("grieta", false)
	if entrenador and not (m.L.get("centro_combate") is Array) and not _arena_muros:
		centro = _en_terraza(_centro_entre(P.position / Main.T, entrenador.position / Main.T), P.position / Main.T)
	elif _salvaje_pos != Vector2.INF and not _arena_muros:
		centro = _en_terraza(_centro_entre(P.position / Main.T, _salvaje_pos / Main.T), P.position / Main.T)
	m.sfx("reto", -5.0)
	P.show_emote("!")
	P.play("reposo")
	await m.wait(0.45)
	m.ui.flash(Color.WHITE, 0.25)
	# la zona del combate: nadie entra; las ánimas salvajes huyen; la gente se asoma a mirar
	if fauna:
		fauna.dispersar(centro)
	if vida:
		vida.combate_inicio(centro, RX / Main.T.x + 0.7, RY / Main.T.y + 0.7, entrenador)
	P.estira = Vector2.ONE
	_cx = centro * Main.T
	m.arena_c = centro
	m.arena_visible = true
	m.cam_fight = true
	m.cam_speed = 2.6
	m.mundo.dist = _dist_mundo() + 1.0
	_entrando = true
	var comp_fuera := comp.visible and not comp.faded and comp.appear > 0.5
	comp.visible = true   # en combate tu ánima siempre está (antes de la historia podía seguir oculta)
	if not comp_fuera:
		comp.appear = 0.0
		comp.at(centro + Vector2(-2.7, 0.2))
	_a_puesto(P, centro + Vector2(-5.9, 0.1))
	if comp_fuera:
		_a_puesto(comp, centro + Vector2(-2.7, 0.2), 140.0)
	if entrenador:
		_a_puesto(entrenador, centro + Vector2(5.9, 0.1))
	var de_pasto := _salvaje_pos != Vector2.INF
	if de_pasto:   # el ánima salvaje que te tocó salta a su lado de la zona
		_rival_actor = m.actor("rival", "animas", k, _salvaje_pos / Main.T, "izq")
		_a_puesto(_rival_actor, centro + Vector2(2.7, 0.2), 140.0)
	else:
		_rival_actor = m.actor("rival", "animas", k, centro + Vector2(2.7, 0.2), "izq")
		_rival_actor.appear = 0.0
	_salvaje_pos = Vector2.INF
	_apartar_gente(centro)
	var espera := 0.0
	while espera < 2.6 and (P.path.size() > 0 or comp.path.size() > 0 or (entrenador != null and entrenador.path.size() > 0) or _rival_actor.path.size() > 0):
		await m.wait(0.05)
		espera += 0.05
	for q in [[P, centro + Vector2(-5.9, 0.1)], [comp, centro + Vector2(-2.7, 0.2)], [_rival_actor, centro + Vector2(2.7, 0.2)]]:
		(q[0] as Actor).path = []
		(q[0] as Actor).at(q[1])
	if entrenador:
		entrenador.path = []
		entrenador.at(centro + Vector2(5.9, 0.1))
		entrenador.face("izq")
	_entrando = false
	P.face("lado")
	P.play("reposo")
	comp.view = "lado"
	comp.play("reposo")
	_rival_actor.view = "izq"
	_rival_actor.play("reposo")
	_armar_yo()
	ri = _luchador(_rival_actor, k, nivel, "der")
	vistos[k] = true
	ri.obj = ""
	if yo.tal.clave and yo.tal.tablero in ["psiqui", "tofu"]:   # Mente Serena / Tercer Ojo: intimida al rival
		ri.atk *= 0.85
	_por_especie(yo)
	_por_especie(ri)
	if _alfa or not _jefe_grieta.is_empty():   # alfa: un 10 % más fuerte, más grande y con halo rojo
		ri.alfa = true
		ri.atk *= 1.1
		ri.def *= 1.1
		ri.max = int(ri.max * (1.6 if not _jefe_grieta.is_empty() else 1.1))
		ri.hp = ri.max
		ri.nombre = ri.nombre + " alfa"
		ri.escala = 1.15 if _jefe_grieta.is_empty() else 1.3   # antes 1,35 / 1,5: el alfa tapaba media arena
		_rival_actor.px_scale *= ri.escala
		_rival_actor.aura = Color(1.0, 0.12, 0.25, 0.8)
	ri.strafe = -1.0
	m.ign = comp
	m.bur = _rival_actor
	m.play_music("combate")
	await m.wait(0.15)
	if entrenador:
		m.ui.show_big("¡%s te desafía!" % _g_rival.get("entrenador", {}).get("titulo", "Tomás"), Color("#ffd27a"), 1.3)
	else:
		m.ui.show_big(("¡Un %s colosal!" if not _jefe_grieta.is_empty() else ("¡Un %s!" if ri.get("alfa", false) else "¡Un %s salvaje!")) % ri.nombre, Color("#ff8080") if ri.get("alfa", false) else Color("#ffd27a"), 1.3)
	if not de_pasto:
		await m._release(_rival_actor)
	else:
		_rival_actor.show_emote("!", 0.9)
	if not comp_fuera:
		P.play("lanzar", true, 10.0)
		await m.wait(0.25)
		await m._release(comp)
	else:
		comp.show_emote("!", 0.9)
		await m.wait(0.3)
	m.ui.set_hp("izq", yo.nombre.to_upper(), yo.nivel, yo.hp, yo.max, Color(TIPO_COL[yo.tipos[0]]))
	m.ui.set_hp("der", ri.nombre.to_upper(), ri.nivel, ri.hp, ri.max, Color(TIPO_COL[ri.tipos[0]]))
	m.create_tween().tween_property(m.ui, "hp_on", 1.0, 0.3)
	ctl.puede_atrapar = _salvaje_ahora and _esfera() != ""
	if OS.get_environment("BOT") != "":
		print("combate: salvaje=", _salvaje_ahora, " esfera=", _esfera())
	_ctl_ataques()
	var wx := Reloj.clima_en(m.L)
	if Reloj.es_lluvia(wx):
		m.ui.show_big("¡A pelear!", Color.WHITE, 1.6, "Tormenta: Agua y Eléctrico se potencian" if wx == "tormenta" else "Lluvia: el Agua se potencia y el Fuego se debilita")
	else:
		m.ui.show_big("¡A pelear!", Color.WHITE, 0.9)
	t_combate = 0.0
	_reset_extra()
	activo = true
	_set_estado("combate")

## tu ánima que pelea: datos, talentos y bonos de su Constelación y su amuleto
func _armar_yo() -> void:
	yo = _luchador(comp, inicial, nivel_yo, "izq")
	yo.tal = Constelacion.talentos(inicial, tableros.get(inicial, []))
	yo.contra_t = 0.0
	yo.regen = 0.0
	yo.obj = String(equipo[0].get("obj", "")) if not equipo.is_empty() else ""
	var bo := Constelacion.bonos(inicial, tableros.get(inicial, []))
	yo.atk *= 1.0 + bo.atk + bo.esp
	yo.def *= 1.0 + bo.def
	# PS (+3 % por nodo) y Vitalidad (+6 % por rango) suben la vida máxima; Velocidad (+3 % por
	# nodo) hace que tu ánima se mueva y recargue más rápido
	yo.max = int(round(yo.max * (1.0 + bo.hp + 0.06 * _tal(yo, "vitalidad"))))
	yo.hp = mini(_hp_yo, yo.max) if _hp_yo > 0 else yo.max
	yo.velx = 1.0 + bo.vel + (0.1 if _dato_obj(yo.obj).has("speed") else 0.0)
	if equipo.is_empty() or equipo[0].get("alfa", false):   # alfa atrapado: un 10 % mejor
		yo.atk *= 1.1
		yo.def *= 1.1
		yo.max = int(yo.max * 1.1)
	# equipamiento del entrenador: porcentajes para todas tus ánimas
	var gt := Botin.totales(gear.eq)
	yo.gear = gt
	yo.atk *= 1.0 + float(gt.get("atk", 0) + gt.get("esp", 0)) / 200.0
	yo.def *= 1.0 + float(gt.get("def", 0)) / 100.0
	yo.max = int(round(yo.max * (1.0 + float(gt.get("hp", 0)) / 100.0)))
	yo.velx *= 1.0 + float(gt.get("vel", 0)) / 100.0
	yo.hp = mini(_hp_yo, yo.max) if _hp_yo > 0 else yo.max

func _ctl_ataques() -> void:
	ctl.ataques = []
	for mv in yo.movs:
		var d: Array = MOV[mv.k]
		ctl.ataques.append({"nombre": d[0], "col": Color(TIPO_COL[d[1]]), "cd": 0.0, "max": d[3] * RITMO_CD})

func _dato_obj(k: String) -> Dictionary:
	if k == "":
		return {}
	if _items.is_empty():
		_items = _js("items")
	return _items.get(k, {})

## la esfera que se lanza: la más sencilla que tengas (la Maestra se guarda)
const ORDEN_ESFERAS := ["esfera", "esfera_rapida", "esfera_red", "esfera_nocturna", "esfera_pesada", "superesfera", "ultraesfera"]
func _esfera() -> String:
	for k in ORDEN_ESFERAS:
		if int(mochila.get(k, 0)) > 0:
			return k
	return "maestra" if int(mochila.get("maestra", 0)) > 0 else ""

func _contar_esferas() -> int:
	var n := 0
	for k in ORDEN_ESFERAS + ["maestra"]:
		n += int(mochila.get(k, 0))
	return n

func _vivos() -> int:
	var n := 0
	for i in equipo.size():
		if i > 0 and int(equipo[i].hp) != 0:
			n += 1
	return n

# ---------------------------------------------------------------- combate completo (js/combat2.js)
## al empezar cada combate: Sinergia vacía, sin Dúo, y los líderes y jefes con sus Hiperpociones
## (1 en los dos primeros gimnasios, 2 después)
func _reset_extra() -> void:
	_chg = {}
	_captura = false
	_syn = 0.0
	_syn_ri = 0.0
	_despedir_duo(true)
	_duo_usos = 0
	_duo_ri_usos = 0
	_huidas = 0
	_furia_t = 0.0
	ctl.carga_i = -1
	var lider: bool = _entrenador != null and _g_rival.get("entrenador", {}).get("lider", false)
	_pociones_ri = (1 if medallas() < 2 else 2) if lider else (2 if not _jefe_grieta.is_empty() else 0)
	ctl.puede_huir = _salvaje_ahora and _jefe_grieta.is_empty() and _legendario == ""
	if not flags.has("tuto_carga") and OS.get_environment("BOT") == "":   # consejo, una sola vez
		flags["tuto_carga"] = true
		m.get_tree().create_timer(2.2).timeout.connect(func():
			if activo:
				m.ui.show_big("Consejo", Color("#ffe080"), 2.6, "Mantén apretado un ataque para cargarlo (hasta ×1,6)"))
	if m.ui.hp.has("izq"):
		m.ui.hp.izq.syn = 0.0
	if m.ui.hp.has("der"):
		m.ui.hp.der.syn = 0.0 if not _salvaje_ahora or _es_jefe() else -1.0

func _es_jefe() -> bool:
	return not _jefe_grieta.is_empty() or _legendario != "" or ri.get("alfa", false) \
		or (_entrenador != null and _g_rival.get("entrenador", {}).get("lider", false))

func _tick_extra(dt: float) -> void:
	# Sinergia: se llena sola en 22 s (la del rival, más lento) y al pelear
	_syn = minf(100.0, _syn + 100.0 / 22.0 * dt)
	if _syn >= 100.0 and not flags.has("tuto_syn") and OS.get_environment("BOT") == "":
		flags["tuto_syn"] = true
		m.sfx("alerta", -10.0)
		m.ui.show_big("¡Sinergia llena!", Color("#ffe080"), 2.6, "Arte: un estallido enorme. Dúo: tu otra ánima te ayuda")
	if not _salvaje_ahora or _es_jefe():
		_syn_ri = minf(100.0, _syn_ri + 100.0 / (22.0 * 1.6) * dt)
	ctl.sinergia = _syn / 100.0
	ctl.esferas = _contar_esferas()
	ctl.puede_duo = _banca() >= 0 and duo.is_empty() and _duo_usos < _duo_max()
	if m.ui.hp.has("izq"):
		m.ui.hp.izq.syn = _syn / 100.0
	if m.ui.hp.has("der") and (not _salvaje_ahora or _es_jefe()):
		m.ui.hp.der.syn = _syn_ri / 100.0
	# ataque cargándose
	if not _chg.is_empty():
		_chg.t += dt
		var k := clampf((_chg.t - 0.28) / 0.7, 0.0, 1.0)
		ctl.carga_i = _chg.i
		ctl.carga_k = k if _chg.t >= 0.28 else 0.0
		if _chg.t >= 0.28 and not _chg.snd:
			_chg.snd = true
			m.sfx("aparece", -12.0)
		if _chg.t >= 0.28:
			var col := Color(TIPO_COL[MOV[yo.movs[_chg.i].k][1]]).lightened(0.3)
			var c: Vector2 = m.body(yo.a)
			if rng.randf() < dt * (18.0 + 30.0 * k):
				var o := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(26, 40)
				m.fx.p_add(c + o, -o * 3.2, 0.3, col, 1.6 + k * 1.4, 0, "")
			if k >= 1.0 and not _chg.get("lleno", false):
				_chg.lleno = true
				m.fx3.glow(m.fx3.cuerpo(yo.a), Color(col.r, col.g, col.b, 0.8), 1.3, 0.25, 1.8)
		if _chg.t >= 1.6:   # no se queda pegado: al llegar al máximo sale solo
			_soltar_carga()
	# el rival: con la Sinergia llena llama a su Dúo (si le queda otra ánima) o desata su Arte Ánima
	if _syn_ri >= 100.0 and ri.busy <= 0.0 and ri.esq <= 0.0 and not ri.caido:
		if _entrenador != null and duo_ri.is_empty() and not _cola.is_empty() and _duo_ri_usos < 3 and rng.randf() < 0.6:
			_invocar_duo_ri()
		else:
			_arte(ri, yo)
	# jefes: furia a media vida y peligros en la arena
	if _es_jefe() and not ri.get("furia", false) and ri.hp > 0 and ri.hp < ri.max * 0.5:
		_furia()
	if ri.get("furia", false):
		_furia_t -= dt
		if _furia_t <= 0.0:
			_furia_t = 5.0
			for i in 2:
				_peligro(yo.a.position + Vector2(rng.randf_range(-34, 34), rng.randf_range(-14, 14)) + yo.vel * 0.3)
	# líderes y jefes: Hiperpoción cuando su ánima está en apuros
	if _pociones_ri > 0 and not ri.get("curado", false) and ri.hp > 0 and ri.hp < ri.max * 0.3 and ri.busy <= 0.0:
		_hiperpocion()
	_tick_duo(dt)
	_tick_duo_ri(dt)

func _invocar_duo_ri() -> void:
	var sig: Array = _cola[0]
	_syn_ri = 0.0
	_duo_ri_usos += 1
	var pos: Vector2 = _dentro(ri.a.position + Vector2(20, -46 if ri.a.position.y > _cx.y else 46))
	var a: Actor = m.A.get("duo_ri")
	if a == null or not is_instance_valid(a):
		a = m.actor("duo_ri", "animas", String(sig[0]), pos / Main.T, "izq")
	else:
		a.setup("animas", String(sig[0]))
		a.position = pos
	a.faded = false
	a.visible = true
	a.appear = 0.0
	m.create_tween().tween_property(a, "appear", 1.0, 0.35)
	duo_ri = _luchador(a, String(sig[0]), int(sig[1]), "der")
	_por_especie(duo_ri)
	duo_ri.t = 8.0
	duo_ri.pensar = 0.9
	vistos[String(sig[0])] = true
	m.sfx("aparece", -5.0)
	m.fx3.onda(m.fx3.pies(a), Color(1.0, 0.55, 0.5, 0.9), 0.2, 1.8, 0.45)
	m.ui.show_big("¡%s llama a %s!" % [_g_rival.get("nombre", "El rival"), duo_ri.nombre], Color("#ffb0a0"), 1.3)

func _tick_duo_ri(dt: float) -> void:
	if duo_ri.is_empty():
		return
	duo_ri.t -= dt
	for mv in duo_ri.movs:
		mv.cd = maxf(0.0, mv.cd - dt)
	if duo_ri.t <= 0.0 or yo.caido or ri.caido:
		_despedir_duo_ri()
		return
	var lado := -1.0 if ri.a.position.y > yo.a.position.y else 1.0
	var meta: Vector2 = yo.a.position + Vector2(150.0 if ri.a.position.x > yo.a.position.x else -150.0, 34.0 * lado)
	var want: Vector2 = (meta - duo_ri.a.position).limit_length(1.0) * clampf(duo_ri.a.position.distance_to(meta) * 3.0, 0.0, 140.0)
	duo_ri.vel = duo_ri.vel.lerp(want, 1.0 - exp(-5.0 * dt))
	_mover(duo_ri, duo_ri.vel / Vector2(1, 0.62), dt)
	duo_ri.pensar -= dt
	if duo_ri.pensar <= 0.0 and duo_ri.busy <= 0.0:
		var listos := []
		for i in duo_ri.movs.size():
			if duo_ri.movs[i].cd <= 0.0 and MOV[duo_ri.movs[i].k][4] != "propio":
				listos.append(i)
		if listos.size() > 0:
			_lanzar(duo_ri, yo, listos[rng.randi() % listos.size()])
		duo_ri.pensar = rng.randf_range(2.4, 3.6)

func _despedir_duo_ri() -> void:
	if duo_ri.is_empty():
		return
	var a: Actor = duo_ri.a
	duo_ri = {}
	if is_instance_valid(a):
		var tw: Tween = m.create_tween()
		tw.tween_property(a, "appear", 0.0, 0.3)
		tw.tween_callback(func(): a.faded = true)

func _soltar_carga() -> void:
	if _chg.is_empty():
		return
	var t: float = _chg.t
	var i: int = _chg.i
	_chg = {}
	ctl.carga_i = -1
	ctl.carga_k = 0.0
	var cm := 1.0 + minf(1.0, (t - 0.28) / 0.7) * 0.6 if t >= 0.28 else 1.0
	if i >= yo.movs.size() or yo.movs[i].cd > 0.0 or yo.caido:
		return
	yo.cm_next = cm
	if cm > 1.05:
		var col := Color(TIPO_COL[MOV[yo.movs[i].k][1]])
		m.fx.pop_text(m.body(yo.a) + Vector2(0, -40), "¡Cargado ×%s!" % String.num(cm, 1).replace(".", ","), Color("#ffe080"), cm > 1.5)
		m.fx3.glow(m.fx3.cuerpo(yo.a), Color(col.r, col.g, col.b, 0.9), 1.0 + cm * 0.5, 0.3, 2.0)
		m.shake = maxf(m.shake, 3.0 * cm)
	_lanzar(yo, ri, i)
	yo.cm_next = 1.0

## Arte Ánima (js/battle.js ultimate): con la Sinergia llena, un estallido enorme de su tipo (potencia 130)
func _arte(f: Dictionary, o: Dictionary) -> void:
	if f == yo and _syn < 100.0:
		m.ui.banner("La Sinergia aún no está cargada.", "izq", Color("#ffb0b0"))
		return
	if f.caido or o.caido or f.busy > 0.0 or f.esq > 0.0:
		return
	if f == yo:
		_syn = 0.0
		_chg = {}
		ctl.carga_i = -1
	else:
		_syn_ri = 0.0
	var tipo: String = f.tipos[0]
	var col := Color(TIPO_COL[tipo])
	f.arte_d = ["Arte Ánima", tipo, 130, 0.0, "zona", 0.0]
	f.busy = 1.3
	f.invul = maxf(f.invul, 0.9)
	var s: Actor = f.a
	m.ui.banner("¡%s desata su ARTE ÁNIMA!" % f.nombre, f.lado, col.lightened(0.25))
	m.sfx("alerta", -6.0)
	Engine.time_scale = 0.5 * Main.VEL
	m.get_tree().create_timer(0.4, true, false, true).timeout.connect(func(): Engine.time_scale = Main.VEL)
	s.play("disparar" if not s.frames("disparar", s.view).is_empty() else "atacar", true, 8.0)
	# se junta la energía, y en el suelo se marca hasta dónde llega: si te alejas o esquivas, no te pega
	var fx3: Efectos3D = m.fx3
	var c := fx3.pies(s)
	const R_ARTE := 4.4   # casi tan lejos como se para el rival (como en el original: 95 de alcance, 110 de distancia)
	fx3.onda(c, Color(col.r, col.g, col.b, 0.55), R_ARTE, R_ARTE, 0.6)
	fx3.onda(c, Color(1, 0.35, 0.25, 0.7) if f == ri else Color(col.r, col.g, col.b, 0.7), 0.2, R_ARTE, 0.6)
	fx3.burst(c + Vector3(0, 0.6, 0), {"n": 40, "life": 0.5, "ring": 1.8, "radial": -9.0, "v": Vector2(0.2, 0.6), "s": Vector2(0.08, 0.16), "expl": 0.2, "grad": fx3.grad([Color(1, 1, 1, 0), col.lightened(0.4), Color(col.r, col.g, col.b, 0)])})
	fx3.glow(c + Vector3(0, 0.7, 0), Color(col.r, col.g, col.b, 0.7), 1.2, 0.55, 2.2)
	fx3.luz(c + Vector3(0, 0.8, 0), col, 3.0, 4.0, 0.6)
	await m.wait(0.6)
	if not activo or f.caido:
		return
	# estalla: anillos que se abren, chispas y una luz fuerte
	c = fx3.pies(s)
	m.ui.flash(col.lightened(0.5), 0.35)
	m.shake = maxf(m.shake, 12.0)
	m.sfx("golpe", -3.0)
	for k in 3:
		fx3.onda(c, Color(col.r, col.g, col.b, 0.9 - k * 0.2), 0.3, 4.5 + k * 1.2, 0.5 + k * 0.15)
	fx3.burst(c + Vector3(0, 0.5, 0), {"tex": "fx_chispa", "n": 60, "life": 0.8, "ring": 0.4, "v": Vector2(5.0, 10.0), "damp": 3.0, "s": Vector2(0.12, 0.24), "grad": fx3.grad([Color.WHITE, col.lightened(0.3), Color(col.r, col.g, col.b, 0)])})
	fx3.burst(c + Vector3(0, 0.3, 0), {"n": 30, "life": 1.2, "ring": 1.0, "dir": Vector3.UP, "spread": 20.0, "v": Vector2(2.0, 4.5), "s": Vector2(0.1, 0.2), "grad": fx3.grad([col.lightened(0.5), Color(col.r, col.g, col.b, 0)])})
	fx3.glow(c + Vector3(0, 0.6, 0), Color(1, 1, 1, 0.9), 2.2, 0.3, 2.4)
	fx3.luz(c + Vector3(0, 1.0, 0), col, 6.0, 8.0, 0.7)
	var ult: String = f.ult
	var cm: float = f.get("cm_ult", 1.0)
	f.ult = "arte"
	f.cm_ult = 1.0
	var dv: Vector2 = (o.a.position - s.position) / Main.T
	if dv.length() <= R_ARTE + 0.3:
		golpe(s, o.a)
	elif o == yo:
		m.fx.pop_text(m.body(o.a) + Vector2(0, -30), "¡Fuera del alcance!", Color("#c8ecff"))
	f.ult = ult
	f.cm_ult = cm

## el jefe entra en furia: pega más, piensa más rápido y caen peligros en la arena
func _furia() -> void:
	ri.furia = true
	_furia_t = 2.0
	ri.pensar = 0.2
	m.sfx("alerta", -4.0)
	m.shake = maxf(m.shake, 9.0)
	m.ui.show_big("¡%s entra en furia!" % ri.nombre, Color("#ff8060"), 1.4)
	m.fx3.aura(ri.a, 1.6)

func _peligro(p: Vector2) -> void:
	p = _dentro(p)
	var fx3: Efectos3D = m.fx3
	var c: Vector3 = m.mundo.to3(p, 0.0)
	var col := Color(TIPO_COL[ri.tipos[0]])
	for k in 3:   # aviso: una marca roja que late un segundo
		fx3.onda(c, Color(1, 0.3, 0.2, 0.85), 1.1, 0.9, 0.33)
		await m.wait(0.33)
		if not activo:
			return
	if terreno and ri.tipos[0] in ["fuego", "electrico"]:
		terreno.impacto(ri.tipos[0], p, true)
	if ri.tipos[0] == "fuego":
		fx3.explosion(c + Vector3(0, 0.3, 0), 0.7)
	else:
		fx3.golpe(c + Vector3(0, 0.4, 0), col.lightened(0.3), 1.6)
	fx3.onda(c, Color(col.r, col.g, col.b, 0.9), 0.2, 1.4, 0.35)
	m.sfx("golpe", -9.0)
	if OS.get_environment("BOT") == "extras":
		print("peligro: a ", int(yo.a.position.distance_to(p)), " px de tu ánima")
	if yo.caido or yo.a.position.distance_to(p) > 44.0:
		return
	if yo.invul > 0.0:
		m.fx.pop_text(m.body(yo.a) + Vector2(0, -30), "¡Esquivó!", Color("#c8ecff"))
		return
	var dmg := maxi(1, int(round(yo.max * 0.09)))
	yo.hp = maxi(0, yo.hp - dmg)
	m.ui.damage("izq", dmg)
	yo.a.flash = 1.0
	m.shake = maxf(m.shake, 6.0)
	m.fx.pop_text(m.body(yo.a) + Vector2(0, -22), str(dmg), Color("#ff9060"))
	if yo.hp <= 0:
		_fin(ri, yo)

## daño del terreno (fuego o agua electrificada) a quien esté encima
func dano_terreno(f: Dictionary, dmg: int, col: Color) -> void:
	if not activo or f.caido or f.hp <= 0 or (not duo.is_empty() and f == duo):
		return
	f.hp = maxi(0, f.hp - dmg)
	m.ui.damage(f.lado, dmg)
	f.a.flash = 0.6
	m.fx.pop_text(m.body(f.a) + Vector2(0, -22), str(dmg), col)
	if f.hp <= 0:
		_fin(ri if f == yo else yo, f)

func _hiperpocion() -> void:
	ri.curado = true
	_pociones_ri -= 1
	var h := int(ri.max * 0.5)
	ri.hp = mini(ri.max, ri.hp + h)
	m.ui.hp.der.hp = float(ri.hp)
	m.ui.hp.der.shown = float(ri.hp)
	m.sfx("aparece", -6.0)
	m.ui.show_big("¡%s usa una Hiperpoción!" % (_g_rival.get("nombre", "El rival") if not _g_rival.is_empty() else "El rival"), Color("#a0ffa0"), 1.2)
	m.fx.pop_text(m.body(ri.a) + Vector2(0, -30), "+%d" % h, Color("#80ff80"), true)
	var c: Vector3 = m.fx3.pies(ri.a)
	m.fx3.burst(c + Vector3(0, 0.4, 0), {"n": 24, "life": 1.0, "ring": 0.6, "dir": Vector3.UP, "spread": 15.0, "v": Vector2(1.0, 2.5), "s": Vector2(0.08, 0.15), "grad": m.fx3.grad([Color(0.7, 1, 0.7, 1), Color(0.4, 1, 0.5, 0)])})
	m.fx3.glow(c + Vector3(0, 0.6, 0), Color(0.6, 1, 0.6, 0.6), 1.4, 0.5, 1.6)

## huir de un salvaje: puede fallar, y cada intento es más fácil (js/battle.js)
func _huir() -> void:
	if not ctl.puede_huir or yo.busy > 0.0 or yo.caido:
		return
	_huidas += 1
	var p := 0.45 + 0.04 * (nivel_yo - int(ri.nivel)) + (_huidas - 1) * 0.15 - (0.2 if ri.get("alfa", false) else 0.0)
	if rng.randf() >= p:
		m.sfx("esquivar", -6.0)
		m.ui.show_big("¡No pudiste escapar!", Color("#ffb0a0"), 1.0)
		yo.busy = 0.8
		return
	activo = false
	_chg = {}
	ctl.carga_i = -1
	_despedir_duo(true)
	_hp_yo = yo.hp
	guardar_lider()
	m.sfx("esquivar", -4.0)
	m.ui.show_big("¡Escapaste sin problemas!", Color("#c8ecff"), 1.0)
	m.create_tween().tween_property(m.ui, "hp_on", 0.0, 0.3)
	await m.wait(0.8)
	ri.caido = true
	await _volver(yo, ri)
	_g_rival = {}
	_cola = []
	_set_estado("mundo")

# ---- Dúo: tu segunda ánima entra a ayudar unos 10 s (1 vez contra salvajes, 3 contra alfas,
# entrenadores, líderes y jefes)
func _duo_max() -> int:
	return 1 if _salvaje_ahora and not ri.get("alfa", false) and _legendario == "" and _jefe_grieta.is_empty() else 3

func _banca() -> int:
	for i in range(1, equipo.size()):
		if int(equipo[i].hp) != 0:
			return i
	return -1

func _invocar_duo() -> void:
	if yo.caido or not duo.is_empty():
		return
	if _syn < 100.0 or _duo_usos >= _duo_max() or _banca() < 0:
		var por := "Ya no puedes invocar más Dúos en este combate." if _duo_usos >= _duo_max() else ("No tienes otra ánima en condiciones." if _banca() < 0 else "La Sinergia aún no está cargada.")
		m.ui.banner(por, "izq", Color("#ffb0b0"))
		return
	var e: Dictionary = equipo[_banca()]
	_syn = 0.0
	_duo_usos += 1
	var pos: Vector2 = _dentro(yo.a.position + Vector2(-20, -46 if yo.a.position.y > _cx.y else 46))
	var a: Actor = m.A.get("duo")
	if a == null or not is_instance_valid(a):
		a = m.actor("duo", "animas", String(e.k), pos / Main.T, "lado")
	else:
		a.setup("animas", String(e.k))
		a.position = pos
	a.faded = false
	a.visible = true
	a.appear = 0.0
	m.create_tween().tween_property(a, "appear", 1.0, 0.35)
	duo = _luchador(a, String(e.k), int(e.nivel), "izq")
	_por_especie(duo)
	duo.t = 10.0
	duo.pensar = 0.6
	var col := Color("#a0e0ff")
	m.sfx("aparece", -5.0)
	m.fx3.onda(m.fx3.pies(a), Color(0.5, 0.85, 1.0, 0.9), 0.2, 1.8, 0.45)
	m.fx3.burst(m.fx3.pies(a) + Vector3(0, 0.5, 0), {"n": 22, "life": 0.7, "r": 0.4, "v": Vector2(1.0, 3.0), "s": Vector2(0.06, 0.14), "grad": m.fx3.grad([Color.WHITE, col, Color(col.r, col.g, col.b, 0)])})
	m.ui.show_big("¡DÚO! %s entra a ayudar" % duo.nombre, Color("#a0e8ff"), 1.3)

func _tick_duo(dt: float) -> void:
	if duo.is_empty():
		return
	duo.t -= dt
	for mv in duo.movs:
		mv.cd = maxf(0.0, mv.cd - dt)
	if duo.t <= 0.0 or ri.caido:
		_despedir_duo(false)
		return
	# se pone a un costado del rival, del lado contrario a tu ánima, y ataca cuando puede
	var lado := -1.0 if yo.a.position.y > ri.a.position.y else 1.0
	var meta: Vector2 = ri.a.position + Vector2(-140.0 if yo.a.position.x < ri.a.position.x else 140.0, 34.0 * lado)
	var want: Vector2 = (meta - duo.a.position).limit_length(1.0) * clampf(duo.a.position.distance_to(meta) * 3.0, 0.0, 150.0)
	duo.vel = duo.vel.lerp(want, 1.0 - exp(-5.0 * dt))
	_mover(duo, duo.vel / Vector2(1, 0.62), dt)
	if duo.a.position.distance_to(yo.a.position) < 30.0:   # no se encima en tu ánima
		duo.a.position = _dentro(duo.a.position + (duo.a.position - yo.a.position).normalized() * 4.0)
	duo.pensar -= dt
	if duo.pensar <= 0.0 and duo.busy <= 0.0:
		var listos := []
		for i in duo.movs.size():
			if duo.movs[i].cd <= 0.0 and MOV[duo.movs[i].k][4] != "propio":
				listos.append(i)
		if listos.size() > 0:
			_lanzar(duo, ri, listos[rng.randi() % listos.size()])
		duo.pensar = rng.randf_range(2.0, 3.0)

func _despedir_duo(callado: bool) -> void:
	if callado:
		_despedir_duo_ri()
	if duo.is_empty():
		return
	var a: Actor = duo.a
	duo = {}
	if not is_instance_valid(a):
		return
	if not callado:
		m.fx.pop_text(m.body(a) + Vector2(0, -30), "%s vuelve" % ANIMA.get(a.key, ["Tu ánima"])[0], Color("#d0d0f0"))
		m.fx3.burst(m.fx3.pies(a) + Vector3(0, 0.5, 0), {"n": 14, "life": 0.6, "r": 0.4, "v": Vector2(0.8, 2.0), "s": Vector2(0.05, 0.1), "grad": m.fx3.grad([Color.WHITE, Color(1, 1, 1, 0)])})
	var tw: Tween = m.create_tween()
	tw.tween_property(a, "appear", 0.0, 0.3)
	tw.tween_callback(func(): a.faded = true)

## tu ánima cayó pero te quedan otras: sale la siguiente
func _siguiente_mio() -> void:
	_chg = {}
	ctl.carga_i = -1
	_despedir_duo(true)
	_hp_yo = 0
	guardar_lider()
	var sig := -1
	for i in range(1, equipo.size()):
		if int(equipo[i].hp) != 0:
			sig = i
			break
	await m.wait(0.6)
	var sitio: Vector2 = comp.position / Main.T
	poner_primero(sig)
	comp.at(sitio)
	comp.appear = 0.0
	comp.view = "lado"
	_armar_yo()
	_ctl_ataques()
	m.ign = comp
	m.play_music("combate")
	m.ui.show_big("¡Adelante, %s!" % yo.nombre, Color("#a8e0ff"), 1.3)
	P.play("lanzar", true, 10.0)
	await m._release(comp)
	m.ui.set_hp("izq", yo.nombre.to_upper(), yo.nivel, yo.hp, yo.max, Color(TIPO_COL[yo.tipos[0]]))
	m.create_tween().tween_property(m.ui, "hp_on", 1.0, 0.3)
	_ctl_ataques()
	ri.caido = false
	activo = true
	_set_estado("combate")

## sube un nivel (Caramelo Raro)
func subir_nivel(i: int) -> void:
	guardar_lider()
	var e: Dictionary = equipo[i]
	e.nivel = int(e.nivel) + 1
	if int(e.hp) > 0:
		e.hp = mini(26 + int(e.nivel) * 3, int(e.hp) + 3)
	if i == 0:
		nivel_yo = e.nivel
		_hp_yo = e.hp
	m.sfx("aparece", -5.0)

## evoluciona con un objeto (núcleos) desde la mochila
func evolucionar_con(i: int, dest: String) -> void:
	if i != 0:
		poner_primero(i)
	await m.wait(0.3)
	_set_estado("trans")
	await _evolucion_a(dest)
	guardar_lider()
	guardar()
	_set_estado("mundo")

## la primera del equipo se fue a la caja: la que queda primera pasa a seguirte
func poner_primero_forzado() -> void:
	var e: Dictionary = equipo[0]
	inicial = e.k
	nivel_yo = int(e.nivel)
	exp_yo = int(e.exp)
	_hp_yo = int(e.hp)
	comp.setup("animas", inicial)
	comp.play("reposo")

func _combate(dt: float) -> void:
	t_combate += dt
	for f in [yo, ri]:
		for mv in f.movs:
			mv.cd = maxf(0.0, mv.cd - dt)
		f.esq_cd = maxf(0.0, f.esq_cd - dt)
		f.invul = maxf(0.0, f.invul - dt)
	for i in mini(yo.movs.size(), ctl.ataques.size()):
		ctl.ataques[i].cd = yo.movs[i].cd
	ctl.esquiva.cd = yo.esq_cd
	if not activo:
		return
	yo.contra_t = maxf(0.0, yo.contra_t - dt)
	_tick_extra(dt)
	if terreno:
		terreno.tick(dt, [yo, ri])
	var savia: bool = yo.has("gear") and yo.gear.uniq.has("savia")
	if (_tal(yo, "regen") > 0 or savia) and yo.hp < yo.max:
		yo.regen += yo.max * 0.006 * (_tal(yo, "regen") + (1 if savia else 0)) * dt
		if yo.regen >= 1.0:
			yo.hp = mini(yo.max, yo.hp + int(yo.regen))
			yo.regen -= int(yo.regen)
			m.ui.hp[yo.lado].hp = float(yo.hp)
	# tu ánima: la mueves tú (más lento mientras carga un ataque); en modo captura la mueve el juego
	# y tú mueves al entrenador
	if _captura:
		_tick_captura(dt)
	else:
		_mover(yo, ctl.dir * 165.0 * yo.get("velx", 1.0) * (0.5 if not _chg.is_empty() else 1.0), dt)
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
	if _salvaje_ahora and ri.hp < ri.max * 0.3:   # un salvaje agotado se mueve más lento: es el momento de capturarlo
		want *= 0.5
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
			ri.pensar = rng.randf_range(2.1, 3.4)
		else:
			ri.pensar = 0.6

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
	var o: Dictionary = yo if (f == ri or f == duo_ri) else ri
	a.position = _dentro(a.position + v * Vector2(1, 0.62) * dt)
	_separar(f)
	if not a.once:
		a.view = "lado" if o.a.position.x > a.position.x else "izq"
		if v.length() > 25.0:
			if a.action != "correr":
				a.play("correr", false, 12.0)
		elif a.action != "reposo":
			a.play("reposo")

## Los pies quedan dentro del rectángulo dibujado, con margen para el cuerpo (ancho a los lados,
## poco arriba y abajo), así ninguna ánima asoma fuera del borde
const MARGEN := Vector2(30, 10)
func _dentro(p: Vector2) -> Vector2:
	var lim := Vector2(RX, RY) - MARGEN
	p.x = clampf(p.x, _cx.x - lim.x, _cx.x + lim.x)
	p.y = clampf(p.y, _cx.y - lim.y, _cx.y + lim.y)
	if _arena_muros:   # cuevas y grietas: tampoco se meten en las paredes (vuelven hacia el centro)
		var k := 0
		while k < 12 and not _pisable(p):
			p = p.move_toward(_cx, 8.0)
			k += 1
	return p

var _arena_muros := false
func _pisable(p: Vector2) -> bool:
	var q := p / Main.T
	var x := int(floor(q.x))
	var y := int(floor(q.y))
	if y < 0 or y >= m.L.rows.size() or x < 0 or x >= String(m.L.rows[y]).length():
		return false
	return String(m.L.get("libres", ".:f")).contains(String(m.L.rows[y])[x])

## las dos ánimas no se meten una dentro de la otra
func _separar(f: Dictionary) -> void:
	var o: Dictionary = yo if f == ri else ri
	if o.is_empty() or o.caido:
		return
	var d: Vector2 = (f.a.position - o.a.position) * Vector2(1, 2.2)
	# los alfas (más grandes) ocupan más lugar: así no se encima uno en el otro
	var minimo: float = (30.0 + 6.0 * (f.a.tam + o.a.tam)) * maxf(float(f.get("escala", 1.0)), float(o.get("escala", 1.0)))
	if d.length() < minimo:
		var n := d.normalized() if d.length() > 0.5 else Vector2(-1 if f.lado == "izq" else 1, 0)
		f.a.position = _dentro(o.a.position + n * minimo / Vector2(1, 2.2))

func _esquivar(f: Dictionary) -> void:
	if f.esq_cd > 0.0 or f.caido:
		return
	var d: Vector2 = ctl.dir if f == yo else Vector2.ZERO
	if d.length() < 0.2:
		var o: Dictionary = ri if f == yo else yo
		var away: Vector2 = f.a.position - o.a.position
		d = Vector2(away.x, away.y * 1.6).normalized().orthogonal() * (1.0 if rng.randf() < 0.5 else -1.0)
	f.dv = Vector2(d.x, d.y * 0.62).normalized() * 330.0
	var espejismo: bool = f.has("gear") and f.gear.uniq.has("espejismo")
	f.esq = 0.22
	f.invul = 0.42 if espejismo else 0.32
	f.esq_cd = 0.75 if espejismo else 1.0
	if f.has("gear") and f.gear.uniq.has("impulso"):
		f.impulso = true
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
	mv.cd = d[3] * RITMO_CD * (1.0 - 0.06 * _tal(f, "celeridad")) / f.get("velx", 1.0)
	if f == yo and yo.has("gear"):
		mv.cd *= 1.0 - float(yo.gear.get("cd", 0)) / 100.0
		if yo.gear.uniq.has("cronos"):
			mv.cd *= 0.7
		if yo.gear.uniq.has("eco") and rng.randf() < 0.12:
			mv.cd = 0.1
		if yo.gear.uniq.has("tempestad"):   # cada 4.º ataque, una onda gratis alrededor de tu ánima
			yo.n_atq = int(yo.get("n_atq", 0)) + 1
			if yo.n_atq % 4 == 0:
				m.get_tree().create_timer(0.35).timeout.connect(_tempestad)
	f.ult = mv.k
	f.cm_ult = float(f.get("cm_next", 1.0))   # ataque cargado: más daño
	f.cm_next = 1.0
	f.busy = 0.75   # tras atacar, un momento antes del siguiente: cada ataque pesa
	if f == yo and not equipo.is_empty():   # el estilo con que pelea decide algunas evoluciones
		var clave := "imp" if d[4] == "cerca" else ("tem" if d[4] in ["dist", "zona"] else "")
		if clave != "":
			equipo[0][clave] = int(equipo[0].get(clave, 0)) + 1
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
	match VIS.get(mv.k, mv.k):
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
			m.sfx("fuego", -6.0); fx3.aura(s, 1.2)
			if not f.get("aura_on", false):   # +40 % por 6 s, sin borrar los bonos que ya tenía
				f.aura_on = true
				f.atk *= 1.4
				m.get_tree().create_timer(6.0).timeout.connect(func():
					f.atk /= 1.4
					f.aura_on = false)
	# los ataques de la prueba 5 no avisan cuándo golpean: se agenda el golpe
	if d[5] > 0.0:
		await m.wait(d[5])
		golpe(s, t)

## los ataques cuerpo a cuerpo corren hasta el rival si está lejos
func _tempestad() -> void:
	if not activo or yo.caido:
		return
	var c: Vector3 = m.fx3.pies(yo.a)
	m.fx3.glow(c + Vector3(0, 0.4, 0), Color(0.6, 0.85, 1.0, 1), 2.6, 0.3, 1.2)
	m.sfx("golpe", -9.0)
	var ult: String = yo.ult
	yo.ult = "zarpazo"
	golpe_zona(yo.a, ri.a, c, 2.6)
	yo.ult = ult

func _acercarse(f: Dictionary, o: Dictionary) -> void:
	var a: Actor = f.a
	var t := 0.0
	a.play("correr", false, 18.0)
	while t < 0.35 and is_inside_tree():
		var d: Vector2 = o.a.position - a.position
		if absf(d.x) < 44.0 and absf(d.y) < 14.0:
			break
		var meta: Vector2 = o.a.position + Vector2(-38.0 if d.x > 0 else 38.0, 0)
		a.position = _dentro(a.position.move_toward(meta, 520.0 * get_process_delta_time()))
		t += get_process_delta_time()
		await Engine.get_main_loop().process_frame

## main.gd pasa aquí los golpes de los ataques
func _tal(f: Dictionary, k: String) -> int:
	return int(f.get("tal", {}).get(k, 0))

func golpe(src: Actor, dst: Actor) -> void:
	if not activo:
		return
	var f: Dictionary = yo if src == yo.a else (duo if not duo.is_empty() and src == duo.a else (duo_ri if not duo_ri.is_empty() and src == duo_ri.a else ri))
	var o: Dictionary = yo if (f == ri or f == duo_ri) else ri
	if dst != o.a or o.caido:
		return
	if o.invul > 0.0:
		var perfecta: bool = o.esq > 0.12
		m.fx.pop_text(m.body(dst) + Vector2(0, -30), "¡Esquiva perfecta!" if perfecta else "¡Esquivó!", Color("#c8ecff"), perfecta)
		if perfecta and o == yo:   # como el original: la esquiva perfecta deja contraatacar (×1,5) y llena Sinergia
			yo.contra_t = maxf(yo.contra_t, 3.0 if _tal(yo, "contra") > 0 else 1.6)
			yo.contra_listo = true
			_syn = minf(100.0, _syn + 12.0)
			m.fx.pop_text(m.body(dst) + Vector2(0, -52), "¡Contraataca!", Color("#ffe080"))
		if perfecta and o == yo:
			Engine.time_scale = 0.3 * Main.VEL
			m.get_tree().create_timer(0.25, true, false, true).timeout.connect(func(): Engine.time_scale = Main.VEL)
		return
	var d: Array = f.arte_d if f.ult == "arte" and f.has("arte_d") else MOV.get(f.ult, MOV.zarpazo)
	var ef := 1.0
	for tp in o.tipos:
		ef *= float(TABLA.get(d[1], {}).get(tp, 1.0))
	# talentos y nodo clave de la Constelación (solo tu ánima los tiene)
	var extra := 1.0
	var cerca: bool = d[4] == "cerca"
	extra *= 1.0 + 0.06 * _tal(f, "fuerza" if cerca else "punteria")
	if f == yo and yo.contra_t > 0.0:
		extra *= 1.0 + 0.15 * _tal(yo, "contra")
		if yo.get("contra_listo", false):
			yo.contra_listo = false
			extra *= 1.5
			m.shake = maxf(m.shake, 6.0)
			m.fx.pop_text(m.body(dst) + Vector2(0, -64), "¡Contraataque!", Color("#ffb040"), true)
	var cm := float(f.get("cm_ult", 1.0))   # ataque cargado (o Arte Ánima)
	extra *= cm
	if f.get("furia", false):
		extra *= 1.2
	if f == yo and yo.tal.get("clave", false) and yo.tal.tablero in ["umbrin", "parker"] and d[1] == "sombra":
		extra *= 1.15
	if o == yo:
		extra *= 1.0 - 0.05 * _tal(yo, "piel")
		if yo.tal.get("clave", false) and yo.tal.tablero in ["guijin", "buppa"] and ef > 1.0:
			extra *= 0.8
	var of: Dictionary = _dato_obj(f.get("obj", ""))
	var oo: Dictionary = _dato_obj(o.get("obj", ""))
	if of.has("boostType") and String(f.obj).trim_prefix("amuleto_") == d[1]:
		extra *= 1.2   # amuleto de su tipo
	if oo.has("taken"):
		extra *= 0.85  # Escama Dura, Escudo Alfa
	var wx := Reloj.clima_en(m.L)   # lluvia: el Agua pega más y el Fuego menos; tormenta: también el Eléctrico
	if Reloj.es_lluvia(wx):
		extra *= 1.25 if d[1] == "agua" else (0.75 if d[1] == "fuego" else (1.2 if d[1] == "electrico" and wx == "tormenta" else 1.0))
	var gf: Dictionary = f.get("gear", {})
	var go: Dictionary = o.get("gear", {})
	if not gf.is_empty():
		extra *= 1.0 + float(gf.tipo.get(d[1], 0)) / 100.0
		if gf.uniq.has("segador") and o.hp < o.max * 0.3:
			extra *= 1.35
		if gf.uniq.has("iniciativa") and not f.get("ya_pego", false):
			extra *= 1.4
		if f.get("impulso", false):
			extra *= 1.3
			f.impulso = false
	if not go.is_empty() and go.uniq.has("centinela") and not o.get("ya_recibio", false):
		extra *= 0.4
	f.ya_pego = true
	o.ya_recibio = true
	var critico := rng.randf() < 0.08 + 0.05 * _tal(f, "ferocidad") + (0.1 if of.has("critAdd") else 0.0) + float(gf.get("crit", 0)) / 100.0
	# el nivel pesa: cada nivel de diferencia es un 6 % más (o menos) de daño
	var por_nivel := clampf(1.0 + 0.06 * (int(f.nivel) - int(o.nivel)), 0.55, 1.7)
	var dmg := int(round(d[2] * 0.2 * f.atk / o.def * ef * extra * por_nivel * rng.randf_range(0.85, 1.0) * (1.5 if critico else 1.0))) + 1
	if f == yo and cerca and _tal(yo, "furia") > 0:
		for mv2 in yo.movs:
			mv2.cd = maxf(0.0, mv2.cd - 0.2 * _tal(yo, "furia"))
	if _captura and o == ri:   # mientras intentas capturar, tus golpes nunca lo debilitan (queda con 1 PS)
		dmg = mini(dmg, maxi(0, o.hp - 1))
	if not go.is_empty() and go.uniq.has("fenix") and not o.get("fenix_usado", false) and o.hp - dmg <= 0:
		o.fenix_usado = true   # Fénix: resiste un golpe mortal una vez por combate
		dmg = maxi(0, o.hp - int(o.max * 0.3))
		m.fx.pop_text(m.body(dst) + Vector2(0, -52), "¡Fénix!", Color("#ffb040"), true)
	o.hp = maxi(0, o.hp - dmg)
	if OS.get_environment("BOT") == "extras":
		print("golpe: ", f.nombre, " -> ", o.nombre, " ", dmg, " (", f.ult, ") hp ", o.hp)
	m.ui.damage(o.lado, dmg)
	# Sinergia: pegar la llena, recibir golpes la baja (como en js/battle.js)
	if f == yo or f == duo:
		_syn = minf(100.0, _syn + 6.0 + float(dmg) / o.max * 60.0)
	elif f == ri or f == duo_ri:
		_syn_ri = minf(100.0, _syn_ri + 6.0 + float(dmg) / o.max * 60.0)
		_syn = maxf(0.0, _syn - 15.0)
	if not gf.is_empty() and gf.uniq.has("vampiro"):
		f.hp = mini(f.max, f.hp + int(ceil(dmg * 0.08)))
	if not go.is_empty() and go.uniq.has("espinas") and cerca and f.hp > 1:
		f.hp = maxi(1, f.hp - int(ceil(dmg * 0.15)))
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
	if terreno and d[1] in ["fuego", "electrico"]:   # el fuego prende la hierba, lo eléctrico el agua
		terreno.impacto(d[1], dst.position, float(d[2]) * cm >= 90.0)
	if o.hp <= 0:
		_fin(yo if f == duo else (ri if f == duo_ri else f), o)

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
	if _esfera() == "":
		m.ui.show_big("¡No te quedan esferas!", Color("#ff9090"), 1.0)
		return
	if OS.get_environment("BOT") != "" and OS.get_environment("BOT") != "captura":
		await _capturar(1.0, [])   # el jugador automático lanza derecho
		return
	_entrar_captura()

# ---------------------------------------------------------------- modo captura (js/capture.js)
const VEL_ENTRENADOR := 150.0

func _entrar_captura() -> void:
	if _captura:
		return
	_captura = true
	_chg = {}
	ctl.carga_i = -1
	var viejo := _cap   # la marca y los puntitos se reutilizan de un combate a otro
	_cap = {"carga": -1.0, "stun": 0.0, "cd": 0.0, "vuelo": false, "mira": viejo.get("mira")}
	if viejo.has("puntos"):
		_cap.puntos = viejo.puntos
	P.position = _dentro(P.position)
	m.sfx("blip", -6.0)
	if not flags.has("tuto_captura"):
		flags["tuto_captura"] = true
		m.ui.show_big("Modo captura", Color("#fff0a0"), 2.6, "Mueve al entrenador. Mantén «Lanzar» y suelta cuando la marca esté sobre el ánima")

func _salir_captura() -> void:
	if not _captura:
		return
	_captura = false
	if _cap.get("mira") and is_instance_valid(_cap.mira):
		_cap.mira.visible = false
	for b in _cap.get("puntos", []):
		b.visible = false
	_cap.carga = -1.0
	m.sfx("blip", -10.0)

## dónde caería la esfera ahora: hacia el ánima, a una distancia que va y viene mientras mantienes
func _punto_mira() -> Vector2:
	var d: Vector2 = ri.a.position - P.position
	var dir := Vector2(d.x, d.y * 1.6).normalized()
	var k := pingpong(_cap.carga * 0.9, 1.0)
	var dist := 50.0 + k * 300.0
	return _dentro(P.position + Vector2(dir.x, dir.y / 1.6) * dist)

func _tick_captura(dt: float) -> void:
	_cap.stun = maxf(0.0, _cap.stun - dt)
	_cap.cd = maxf(0.0, _cap.cd - dt)
	# el entrenador se mueve (más lento mientras apunta; aturdido no)
	var v: Vector2 = ctl.dir * VEL_ENTRENADOR * (0.6 if _cap.carga >= 0.0 else 1.0)
	if _cap.stun > 0.0:
		v = _cap.get("empuje", Vector2.ZERO)
		_cap.empuje = v * 0.9
	P.position = _dentro(P.position + v * Vector2(1, 0.62) * dt)
	if v.length() > 20.0 and _cap.stun <= 0.0:
		if absf(v.x) > absf(v.y):
			P.view = "lado" if v.x > 0 else "izq"
		else:
			P.view = "frente" if v.y > 0 else "espalda"
		if P.action != "caminar":
			P.play("caminar", false, 9.0)
	elif P.action == "caminar":
		P.play("reposo")
	# si el rival te toca, te aturde
	var g: Vector2 = (P.position - ri.a.position) * Vector2(1, 1.6)
	if _cap.stun <= 0.0 and not ri.caido and g.length() < 44.0:
		_cap.stun = 1.2
		_cap.carga = -1.0
		_cap.empuje = g.normalized() / Vector2(1, 1.6) * 240.0
		P.flash = 1.0
		m.shake = maxf(m.shake, 4.0)
		m.sfx("golpe", -8.0)
		m.fx.pop_text(m.body(P) + Vector2(0, -30), "¡Ay! Aturdido", Color("#ffb0b0"))
	# apuntar: una marca en el suelo
	if _cap.carga >= 0.0:
		_cap.carga += dt
		var q := _punto_mira()
		if _cap.mira == null or not is_instance_valid(_cap.mira):
			_cap.mira = _nueva_mira()
		_cap.mira.visible = true
		_cap.mira.position = m.mundo.to3(q, 0.0) + Vector3(0, 0.05, 0)
		var sobre: bool = ((ri.a.position - q) / Main.T).length() < 0.95
		(_cap.mira.material_override as StandardMaterial3D).albedo_color = Color(1, 0.9, 0.3, 0.95) if sobre else Color(1, 1, 1, 0.75)
		_cap.mira.scale = Vector3.ONE * (0.55 + 0.05 * sin(t_combate * 12.0))
		P.face_to(q)
		# el arco que hará la esfera, en puntitos
		if not _cap.has("puntos"):
			_cap.puntos = []
			for i in 7:
				var b = m.fx3._bill_nuevo("fx_glow", true, true)
				(b.material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, 0.7)
				b.scale = Vector3.ONE * 0.16
				m.fx3.add_child(b)
				_cap.puntos.append(b)
		var a3: Vector3 = m.fx3.pies(P) + Vector3(0, 1.0, 0)
		var b3: Vector3 = m.mundo.to3(q, 0.0) + Vector3(0, 0.25, 0)
		var alto := 0.8 + ((q - P.position) / Main.T).length() * 0.35
		for i in _cap.puntos.size():
			var k: float = (i + 1.0 + fmod(t_combate * 3.0, 1.0)) / (_cap.puntos.size() + 1.0)
			_cap.puntos[i].visible = k < 1.0
			_cap.puntos[i].position = a3.lerp(b3, k) + Vector3(0, sin(k * PI) * alto, 0)
	else:
		if _cap.mira and is_instance_valid(_cap.mira):
			_cap.mira.visible = false
		for b in _cap.get("puntos", []):
			b.visible = false
	# tu ánima te protege: se pone entre tú y el rival y lo ataca si se te acerca
	var e: Dictionary = ri
	var ang: Vector2 = (e.a.position - P.position)
	var punto: Vector2 = P.position + ang.limit_length(90.0) * 0.6 + ang.normalized().orthogonal() * 30.0
	var want: Vector2 = (punto - yo.a.position).limit_length(1.0) * clampf(yo.a.position.distance_to(punto) * 3.0, 0.0, 150.0)
	_mover(yo, want / Vector2(1, 0.62), dt)
	if not e.caido and (g.length() < 150.0 or e.busy > 0.0) and yo.busy <= 0.0 and rng.randf() < dt * 1.2:
		for i in yo.movs.size():
			var mk: String = yo.movs[i].k
			if yo.movs[i].cd <= 0.0 and MOV[mk][4] != "propio" and MOV[mk][2] > 0:
				_lanzar(yo, ri, i)
				break

func _nueva_mira() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	qm.orientation = PlaneMesh.FACE_Y
	mi.mesh = qm
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.no_depth_test = true
	mt.albedo_texture = m.mundo.tex3("fx_anillo")
	mi.material_override = mt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.fx3.add_child(mi)
	return mi

## suelta: la esfera vuela en arco al punto marcado y solo atrapa si cae sobre el ánima
func _lanzar_arco() -> void:
	var bola := _esfera()
	if bola == "":
		_cap.carga = -1.0
		return
	var q := _punto_mira()
	_cap.carga = -1.0
	if _cap.mira and is_instance_valid(_cap.mira):
		_cap.mira.visible = false
	for b in _cap.get("puntos", []):
		b.visible = false
	_cap.cd = 0.9
	_cap.vuelo = true
	mochila[bola] = int(mochila[bola]) - 1
	ctl.puede_atrapar = _esfera() != ""
	P.play("disparar" if not P.frames("disparar", P.view).is_empty() else "reposo")
	m.sfx("lanzar", -5.0)
	var a3: Vector3 = m.fx3.pies(P) + Vector3(0, 1.0, 0)
	var b3: Vector3 = m.mundo.to3(q, 0.0) + Vector3(0, 0.25, 0)
	var dist: float = ((q - P.position) / Main.T).length()
	var dur := 0.25 + dist * 16.0 / 520.0
	var alto := 0.8 + dist * 0.35
	var esfera = m.fx3._bill("fx_glow", Color(1, 0.35, 0.3, 1), 0.6)
	m.fx3.add_child(esfera)
	var t := 0.0
	while t < dur and is_inside_tree():
		t += get_process_delta_time()
		var k := clampf(t / dur, 0.0, 1.0)
		esfera.position = a3.lerp(b3, k) + Vector3(0, sin(k * PI) * alto, 0)
		if rng.randf() < 0.5:
			m.fx3.glow(esfera.position, Color(1, 1, 1, 0.5), 0.2, 0.2, 1.0)
		await Engine.get_main_loop().process_frame
	_cap.vuelo = false
	if not activo:
		m.fx3._fin(esfera)
		return
	# ¿cayó sobre el ánima?
	var dd: float = ((ri.a.position - q) / Main.T).length()
	var maestra := float(_dato_obj(bola).get("ball", 1.0)) >= 100.0
	if OS.get_environment("BOT") == "captura":
		print("captura: cayó a ", snappedf(dd, 0.01), " casillas del ánima (invul ", ri.invul, ")")
	var fallo := ""
	if ri.caido or (dd > 0.95 and not maestra):
		fallo = "¡Fallaste!"
	elif ri.invul > 0.0 and not maestra:
		fallo = "¡Esquivó la esfera!"
	if fallo != "":
		m.sfx("blip", -6.0)
		m.fx.pop_text(m.body(ri.a) + Vector2(0, -30) if fallo != "¡Fallaste!" else q + Vector2(0, -20), fallo, Color("#ffd0d0"))
		var tw: Tween = m.create_tween()   # rebota y se pierde
		tw.tween_property(esfera, "position", esfera.position + Vector3(rng.randf_range(-0.8, 0.8), 0.5, rng.randf_range(-0.4, 0.4)), 0.2)
		tw.tween_property(esfera, "position:y", 0.1, 0.2)
		tw.tween_callback(m.fx3._fin.bind(esfera))
		return
	# ¡cayó encima! bonos como en el original
	var bonus := 1.0
	var notas: Array = []
	if dd < 0.4:
		bonus *= 1.2
		notas.append("¡Lanzamiento preciso!")
	var mira_der: bool = ri.a.view == "lado"
	if (mira_der and P.position.x < ri.a.position.x) or (not mira_der and P.position.x > ri.a.position.x):
		bonus *= 1.3
		notas.append("¡Por la espalda!")
	if ri.busy > 0.0:
		bonus *= 1.3
		notas.append("¡Momento perfecto!")
	m.fx3._fin(esfera)
	for i in notas.size():
		m.fx.pop_text(m.body(ri.a) + Vector2(0, -40 - i * 18), notas[i], Color("#fff080"))
	await _capturar(bonus, notas, bola)

## la esfera ya llegó al ánima: entra, se sacude y, con suerte, se queda
func _capturar(bonus: float, _notas: Array, bola := "") -> void:
	if bola == "":
		bola = _esfera()
		if bola == "":
			return
		mochila[bola] = int(mochila[bola]) - 1
		ctl.puede_atrapar = _esfera() != ""
	_atrapando = true
	if OS.get_environment("BOT") != "":
		print("atrapar: lanzo ", bola, ", PS del rival ", ri.hp, "/", ri.max)
	# como en el juego: cuanto menos vida y más fácil la especie, mejor; cada esfera tiene su fuerza
	var tasa := float(Menu.ESP.get(ri.k, {}).get("catch", 120)) / 255.0
	var mult := float(_dato_obj(bola).get("ball", 1.0))
	if bola == "esfera_nocturna" and (not Reloj.de_dia() or L_cueva()):
		mult = 2.5
	elif bola == "esfera_red" and ("agua" in ri.tipos or "bicho" in ri.tipos):
		mult = 2.5
	elif bola == "esfera_rapida" and t_combate < 8.0:
		mult = 3.0
	elif bola == "esfera_pesada" and ri.nivel >= 25:
		mult = 2.0
	var prob := 1.0 if mult >= 100.0 else clampf((1.0 - float(ri.hp) / ri.max * 0.8) * (0.55 + tasa) * mult, 0.08, 0.97)
	if ri.get("alfa", false) and mult < 100.0:
		prob *= 0.6   # los alfas se resisten
	if mult < 100.0:
		prob = clampf(prob * bonus, 0.08, 0.97)
	var rival: Actor = ri.a
	ri.busy = 99.0
	var b3: Vector3 = m.fx3.pies(rival) + Vector3(0, 0.6, 0)
	var esfera = m.fx3._bill("fx_glow", Color(1, 0.35, 0.3, 1), 0.7)
	m.fx3.add_child(esfera)
	if not _captura:   # lanzamiento directo (jugador automático)
		P.play("disparar" if not P.frames("disparar", P.view).is_empty() else "reposo")
		m.sfx("lanzar", -5.0)
		var a3: Vector3 = m.fx3.pies(P) + Vector3(0, 1.0, 0)
		var t := 0.0
		while t < 0.5 and is_inside_tree():
			t += get_process_delta_time()
			var k := clampf(t / 0.5, 0.0, 1.0)
			esfera.position = a3.lerp(b3, k) + Vector3(0, sin(k * PI) * 1.6, 0)
			await Engine.get_main_loop().process_frame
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
	_salir_captura()
	m.fx3.glow(esfera.position, Color(1, 0.95, 0.6, 1), 1.0, 0.3, 1.6)
	m.fx3._fin(esfera)
	m.play_music("victoria")
	m.create_tween().tween_property(m.ui, "hp_on", 0.0, 0.3)
	var nombre: String = ri.nombre
	var nueva := {"k": ri.k, "nivel": ri.nivel, "exp": 0, "hp": -1}
	if ri.get("alfa", false):
		nueva.alfa = true
		stats["alpha_win"] = int(stats.get("alpha_win", 0)) + 1
		nombre = nombre.trim_suffix(" alfa") + " alfa"
	_alfa = false
	flags["atrapado_" + ri.k] = true
	if _legendario != "":
		flags["leg_" + _legendario] = true
		_legendario = ""
		if flags.get("leg_silvaneo", false) and flags.get("leg_auroros", false) and flags.get("leg_marealis", false):
			flags["trio_done"] = true
	var a_caja := equipo.size() >= MAX_EQUIPO
	if not a_caja:
		equipo.append(nueva)
		m.ui.show_big("¡Atrapaste a %s!" % nombre, Color("#ffe080"), 2.0)
	else:
		caja.append(nueva)
		m.ui.show_big("¡Atrapaste a %s! (equipo lleno: se fue a la PC)" % nombre, Color("#ffe080"), 2.0)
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
	await m.ui.say("", ("%s se guardó en la PC de los Centros Ánima." if a_caja else "%s se une a tu equipo. En el menú (Ánimas) puedes ponerla primera para que pelee.") % nombre)
	await m.ui.close_dialog()
	if not _jefe_grieta.is_empty():   # atrapaste al alfa colosal: también cuenta
		var jg := _jefe_grieta
		_jefe_grieta = {}
		await Historia.jefe_vencido(self, jg)
		return
	_set_estado("mundo")

func _fin(gana: Dictionary, pierde: Dictionary) -> void:
	activo = false
	_salir_captura()
	_chg = {}
	ctl.carga_i = -1
	_despedir_duo(true)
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
		for e in equipo:   # ganar juntas sube el vínculo (como en js/battle.js)
			if int(e.get("hp", -1)) != 0 or e == equipo[0]:
				sumar_vinculo(e, 2)
		m.fx.pop_text(m.body(comp) + Vector2(0, -36), "+%d EXP" % (pierde.nivel * 9), Color("#a8f080"))
		var tw: Tween = m.create_tween()
		tw.tween_property(pierde.a, "appear", 0.0, 0.4)
		P.face("frente")
		P.play("animar", false, 4.0)
		m._hops(comp, 3, 16.0)
		_hp_yo = yo.hp
		await m.wait(2.2)
		P.play("reposo")
		if _salvaje_ahora:   # para las misiones
			stats["win_" + mapa] = int(stats.get("win_" + mapa, 0)) + 1
			if pierde.get("alfa", false):
				stats["alpha_win"] = int(stats.get("alpha_win", 0)) + 1
		var gt := Botin.totales(gear.eq)
		exp_yo += int(round(pierde.nivel * 9 * (1.0 + float(gt.get("exp", 0)) / 100.0)))
		for i in range(1, equipo.size()):   # el resto del equipo aprende mirando (la mitad)
			var e: Dictionary = equipo[i]
			if int(e.hp) == 0:
				continue
			e.exp = int(e.exp) + pierde.nivel * 9 / 2
			while int(e.exp) >= int(e.nivel) * 14 + 20:
				e.exp = int(e.exp) - (int(e.nivel) * 14 + 20)
				e.nivel = int(e.nivel) + 1
		while exp_yo >= exp_necesaria():
			exp_yo -= exp_necesaria()
			nivel_yo += 1
			if not equipo.is_empty():
				sumar_vinculo(equipo[0], 2)
			_hp_yo = mini(26 + nivel_yo * 3, yo.hp + 3) if _hp_yo > 0 else -1
			m.sfx("aparece", -5.0)
			m.ui.show_big("¡%s sube al nivel %d!" % [yo.nombre, nivel_yo], Color("#ffe080"), 1.8)
			comp.flash = 1.0
			await m.wait(1.9)
		await _evolucionar()
		# botín de equipamiento: los salvajes sueltan poco; alfas, jefes y legendarios, mucho y mejor
		var jefe: bool = not _jefe_grieta.is_empty() or (_entrenador != null and _cola.is_empty() and _g_rival.get("entrenador", {}).get("lider", false))
		var pieza := Botin.soltar(int(pierde.nivel), _salvaje_ahora, pierde.get("alfa", false), jefe, _legendario != "",
			m.L.get("grieta", false), gt, int(gear.sig))
		if not pieza.is_empty():
			gear.sig = int(gear.sig) + 1
			var rz: Dictionary = Botin.RAREZA[int(pieza.rar)]
			if gear.bolsa.size() < Botin.MAX_BOLSA:
				gear.bolsa.append(pieza)
				m.ui.show_big("¡Botín!", Botin.color(pieza), 2.0, "%s (%s)" % [Botin.nombre(pieza), rz.name])
			else:
				gear.frag = int(gear.frag) + int(rz.frag)
				m.ui.show_big("¡Botín!", Botin.color(pieza), 2.0, "Bolsa llena: +%d fragmentos" % int(rz.frag))
			m.sfx("aparece", -5.0)
			if OS.get_environment("BOT") != "":
				print("botín: ", Botin.nombre(pieza), " (", rz.name, ")")
			await m.wait(2.1)
		# catalizador de fusión: a veces lo suelta un alfa salvaje (Altar de Quimeras, Ciudad Roca)
		if _salvaje_ahora and pierde.get("alfa", false) and _jefe_grieta.is_empty() and rng.randf() < 0.12:
			var cat := Quimeras.catalizador_de(pierde.k, rng)
			dar(cat, 1)
			m.sfx("aparece", -5.0)
			m.ui.show_big("¡Catalizador!", Color("#f0a0ff"), 2.0, "%s (Altar de Quimeras)" % nombre_objeto(cat))
			await m.wait(2.1)
		if _entrenador and not _cola.is_empty():
			await _siguiente_rival()
			return
	else:
		m.ui.show_big("%s no puede más…" % yo.nombre, Color("#ffb0a0"), 1.8)
		if not equipo.is_empty():
			sumar_vinculo(equipo[0], -3)
		await m.wait(2.0)
		if _vivos() > 0:
			await _siguiente_mio()
			return
		if not _g_rival.is_empty() and _g_rival.entrenador.get("al_final", "") == "prof_codice":
			# el primer combate con el rival sigue la historia aunque pierdas
			await _volver(gana, pierde)
			var g0 := _g_rival
			_entrenador = null
			_g_rival = {}
			_cola = []
			flags[g0.entrenador.flag] = true
			_set_estado("dialogo")
			await m.ui.say("Rival", "¡Ja! ¡Gané! ¡Soy un genio! ...Bueno, tampoco lo has hecho mal.")
			await Historia.al_final(self, "prof_codice", g0)
			await m.ui.close_dialog()
			guardar()
			_set_estado("mundo")
			return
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
		if e.has("flag_extra"):
			flags[e.flag_extra] = true
		var premio := int(e.get("premio", 0))
		dinero += premio
		_set_estado("dialogo")
		await m.ui.say(g.nombre, e.pierde)
		if e.get("lider", false):
			m.play_music("victoria")
			m.ui.show_big("¡%s!" % String(e.medalla).to_upper(), Color("#ffe080"), 2.4)
			m.sfx("aparece", -4.0)
			await m.ui.say("", "Recibes la %s y %d monedas. La ves en tu Ficha de entrenador." % [e.medalla, premio])
			if e.has("regalo") and nombre_objeto(e.regalo) != e.regalo:
				dar(e.regalo, 1)
				await m.ui.say(g.nombre, "Llévate también este %s. Equípalo a un ánima para potenciar sus ataques." % nombre_objeto(e.regalo))
			_armar_gente_de_nuevo()
		elif premio > 0:
			await m.ui.say("", "Recibes %d monedas." % premio)
		if String(e.get("despues", "")) != "" and not e.has("al_final"):
			await m.ui.say(g.nombre, e.despues)
		if e.has("al_final"):
			await Historia.al_final(self, e.al_final, g)
		await m.ui.close_dialog()
	elif gana == yo and not _jefe_grieta.is_empty():
		var jg := _jefe_grieta
		_jefe_grieta = {}
		await Historia.jefe_vencido(self, jg)
	elif gana != yo:
		# como en el juego: vuelves al último Centro Ánima (o a casa) y te curan
		if mapa == "dng":
			_cerrar_grieta()
			_jefe_grieta = {}
		var cura: String = flags.get("ultima_cura", "casa_jugador")
		var donde := [7.5, 5.2, "frente"] if cura.begins_with("centro") else [6.5, 4.7, "frente"]
		curar_equipo()
		cambiar_mapa(cura, donde, "Corres con %s de vuelta al %s. Después de descansar, todo tu equipo vuelve a estar listo." % [yo.nombre, "Centro Ánima" if cura.begins_with("centro") else "hogar"])
		return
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
	vistos[String(sig[0])] = true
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
	if not equipo.is_empty():
		guardar_lider()
	var nuevo := evo_destino(equipo[0] if not equipo.is_empty() else {"k": inicial, "nivel": nivel_yo}, "", L_cueva(), Reloj.de_dia())
	if nuevo == "":
		return
	await _evolucion_a(nuevo)

func _evolucion_a(nuevo: String) -> void:
	var viejo: String = inicial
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
	_despedir_duo(true)
	ctl.puede_huir = false
	m.cam_fight = false
	m.arena_visible = false
	# sin pantalla negra: el que perdió se desvanece y cada uno sigue donde quedó
	var twf: Tween = m.create_tween()
	twf.tween_property(pierde.a, "appear", 0.0, 0.35)
	await twf.finished
	pierde.a.faded = true
	pierde.a.appear = 1.0
	yo.caido = false
	if _rival_actor:
		_rival_actor.faded = true
	comp.appear = 1.0
	comp.faded = false
	comp.play("reposo")
	P.play("reposo")
	if _entrenador and not _g_rival.is_empty() and _g_rival.has("x"):   # el entrenador vuelve caminando a su lugar
		_entrenador.face("izq")
		_a_puesto(_entrenador, Vector2(_g_rival.x, _g_rival.y), 60.0)
		var ent := _entrenador
		var vista := String(_g_rival.get("vista", "frente"))
		get_tree().create_timer(3.5).timeout.connect(func():
			if is_instance_valid(ent) and ent.path.is_empty():
				ent.face(vista))
	elif _entrenador and not _pos_antes.is_empty():
		_a_puesto(_entrenador, _pos_antes[2] / Main.T, 60.0)
	_rastro.clear()
	m.cam_follow = P
	m.cam_speed = 4.0
	m.mundo.dist = _dist_mundo()
	m.play_music(m.L.get("musica", "pueblo"))
	_salvaje_ahora = false
	_alfa = false
	ctl.puede_atrapar = false
	for q in _apartados:   # los que salieron de la zona vuelven a su lugar
		var a: Actor = q[0]
		if is_instance_valid(a) and a.visible:
			_a_puesto(a, q[1] / Main.T, 50.0)
	_apartados.clear()
	if fauna:
		fauna.mostrar()
	if vida:
		vida.combate_fin()
	await m.wait(0.3)

# ---------------------------------------------------------------- Grietas Ánima
## nivel del equipo: el promedio de tus tres ánimas más fuertes
func nivel_equipo() -> int:
	guardar_lider()
	var l: Array = []
	for e in equipo:
		l.append(int(e.nivel))
	l.sort()
	l.reverse()
	var n := mini(3, l.size())
	var t := 0
	for i in n:
		t += l[i]
	return int(round(float(t) / maxi(1, n)))

func entrar_grieta(tema: String) -> void:
	var p := P.position / Main.T
	Config.grieta = {"tema": tema, "piso": 1, "semilla": rng.randi_range(1000, 99999), "ret": [mapa, snappedf(p.x, 0.01), snappedf(p.y + 0.4, 0.01)]}
	await ir_piso("")

## genera el piso actual y entra (misma semilla, misma grieta; cada piso, distinto)
func ir_piso(aviso: String) -> void:
	var G: Dictionary = Config.grieta
	var L2 := Grieta.generar(G.tema, int(G.piso), int(G.semilla) + int(G.piso) * 101, nivel_equipo())
	G.L = L2
	m.sfx("aparece", -6.0)
	await cambiar_mapa("dng", L2.inicio, aviso)

func _cerrar_grieta() -> void:
	for k in flags.keys():
		if String(k).begins_with("dng_"):
			flags.erase(k)
	Config.grieta = {}

func salir_grieta(aviso: String) -> void:
	if Config.grieta.is_empty():
		return
	var r: Array = Config.grieta.ret
	_cerrar_grieta()
	await cambiar_mapa(r[0], [r[1], r[2], "frente"], aviso)

## ánimas que saben salir de una grieta: Teletransporte (Mente) o Excavar (Roca)
func escapista() -> Dictionary:
	for e in equipo:
		if int(e.hp) != 0:
			var tp: Array = ANIMA.get(e.k, ["", []])[1]
			if "mente" in tp or "roca" in tp:
				return e
	return {}

## en cuevas y grietas el combate se hace donde haya más espacio abierto cerca de ti
func _centro_abierto(p: Vector2) -> Vector2:
	var rx := RX / Main.T.x - 0.6
	var ry := RY / Main.T.y - 0.4
	var libres: String = m.L.get("libres", ".:f")
	var mejor := p
	var mv := -1
	for dy in range(-5, 6):
		for dx in range(-6, 7):
			var c := Vector2(floor(p.x) + dx + 0.5, floor(p.y) + dy + 0.5)
			var n := 0
			for yy in range(int(-ry), int(ry) + 1):
				for xx in range(int(-rx), int(rx) + 1):
					var x := int(c.x) + xx
					var y := int(c.y) + yy
					if y >= 0 and y < m.L.rows.size() and x >= 0 and x < String(m.L.rows[y]).length() and libres.contains(String(m.L.rows[y])[x]):
						n += 1
			n -= int(absf(dx) + absf(dy))   # a igual espacio, lo más cerca
			if n > mv:
				mv = n
				mejor = c
	return mejor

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
		await Engine.get_main_loop().process_frame
	ctl.dir = Vector2.ZERO
	print("bot: llegó a ", P.position / Main.T, " (quería ", dest, ") estado ", estado)

func _esperar_estado(e: String) -> void:
	while estado != e and is_inside_tree():
		await Engine.get_main_loop().process_frame

func _pelear_bot() -> void:
	ctl.bot = true
	var orden := [0, 1, 0, 2, 0, 3, 1, 0]
	var n := 0
	var t := 0.0
	while (estado == "combate" or estado == "trans") and is_inside_tree():
		await Engine.get_main_loop().process_frame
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
	if OS.get_environment("BOT") == "todos":
		await _bot_todos()
		return
	if OS.get_environment("BOT") == "historia":
		await _bot_historia()
		return
	if OS.get_environment("BOT") == "grieta":
		await _bot_grieta()
		return
	if OS.get_environment("BOT") == "pantallas":
		await _bot_pantallas()
		return
	if OS.get_environment("BOT") == "ver":   # se para en VER=x,y y deja correr el tiempo (fotos con FOTO_CADA)
		flags["got_starter"] = true
		var v := OS.get_environment("VER").split(",")
		if v.size() == 2:
			P.at(Vector2(float(v[0]), float(v[1])))
		var cam := OS.get_environment("CAMINAR").split(",")   # CAMINAR=1,0: camina en esa dirección
		if cam.size() == 2:
			ctl.bot = true
			ctl.dir = Vector2(float(cam[0]), float(cam[1]))
		if OS.get_environment("FUEGO") != "":   # prueba: prende la hierba alta alrededor
			await m.wait(1.0)
			var t0 := Vector2i(int(floor(P.position.x / Main.T.x)), int(floor(P.position.y / Main.T.y)))
			for dy in range(-3, 4):
				for dx in range(-4, 5):
					if rng.randf() < 0.3:
						terreno.prender(t0 + Vector2i(dx, dy))
			print("fuego: ", terreno.fuegos.size(), " fuegos")
		if OS.get_environment("FUNDIDO") != "":   # prueba: deja el fundido de rombos a medias
			await m.wait(2.0)
			m.ui.fade_a = float(OS.get_environment("FUNDIDO"))
		if OS.get_environment("HABLAR") == "compa":   # prueba: hablar con tu ánima
			await m.wait(3.0)
			comp.visible = true
			comp.faded = false
			comp.position = P.position + Vector2(0, 0.9) * Main.T
			print("prueba compa: equipo=", equipo.size())
			_hablar({"tipo": "compa"})
		await m.wait(float(OS.get_environment("SEG")) if OS.get_environment("SEG") != "" else 10.0)
		m.get_tree().quit()
		return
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
	if OS.get_environment("BOT") == "fauna":   # prueba: ánimas visibles, sigilo, cebo y captura por sorpresa
		flags["got_starter"] = true
		mochila["esfera"] = 5
		mochila["baya_dulce"] = 2
		await m.wait(1.0)
		print("FAUNA max ", fauna.maximo, " vivas ", fauna.lista.size(), " spots ", fauna.spots.size())
		for c in fauna.lista:
			print("  ", c.k, " nv", c.nv, " brava ", c.brava, " emb ", c.emboscada, " manada ", c.manada, " en ", c.a.position / Main.T)
		ctl.bot = true
		# 1) cebo delante de una tímida: se acerca a comer
		var c0: Dictionary = {}
		for c in fauna.lista:
			if not c.brava and not c.emboscada:
				c0 = c
				break
		if c0.is_empty():
			c0 = fauna.lista[0]
			c0.brava = false
		sigilo = true
		P.position = c0.a.position + Vector2(-5.5, 0) * Main.T
		if not _libre(P.position / Main.T):
			P.position = c0.a.position + Vector2(5.5, 0) * Main.T
		P.face_to(c0.a.position)
		await m.wait(0.5)
		fauna.poner_cebo(c0.a.position + Vector2(-1.5, 0) * Main.T)
		await m.wait(4.0)
		print("FAUNA tras cebo: estado ", c0.est, " dist al cebo ", ((c0.a.position - fauna.cebos[0].p) / Main.T).length() if not fauna.cebos.is_empty() else -1.0)
		# 2) esfera por sorpresa
		_boton("esfera_campo")
		var t0 := 0.0
		while t0 < 4.0 and fauna.en(_mira_campo(), 0.3).is_empty():
			t0 += get_process_delta_time()
			await Engine.get_main_loop().process_frame
		_boton("esfera_campo_fin")
		await m.wait(4.5)
		while m.ui.dlg_on:
			m.ui.avanzar(false)
			await m.wait(0.4)
		print("FAUNA tras esfera: equipo ", equipo.size(), " sorpresas ", stats.get("stealth_catch", 0), " estado ", estado)
		# 3) una brava te persigue y empieza el combate
		sigilo = false
		var c1: Dictionary = fauna.lista[0] if not fauna.lista.is_empty() else {}
		if not c1.is_empty():
			c1.brava = true
			c1.emboscada = false
			c1.a.visible = true
			P.position = c1.a.position + Vector2(-3.0, 0) * Main.T
			print("FAUNA c1 est ", c1.est, " t0 ", c1.t0)
			var t1 := 0.0
			while estado == "mundo" and t1 < 6.0:
				t1 += get_process_delta_time()
				if Engine.get_process_frames() % 30 == 0:
					print("   c1 ", c1.est, " dist ", ((c1.a.position - P.position) / Main.T).length(), " P ", P.position / Main.T, " en lista ", fauna.lista.has(c1))
				await Engine.get_main_loop().process_frame
			print("FAUNA persecución: estado ", estado, " tras ", snappedf(t1, 0.1), " s")
		await m.wait(3.0)
		m.get_tree().quit()
		return
	if OS.get_environment("BOT") == "vida":   # prueba: paseas por el pueblo mientras la gente vive (VIDA_RAPIDO acelera)
		flags["got_starter"] = true
		comp.visible = true
		comp.faded = false
		if OS.get_environment("PX") != "" and (OS.get_environment("MAPA") == "" or OS.get_environment("MAPA") == mapa):   # solo en el mapa de partida
			P.at(Vector2(float(OS.get_environment("PX")), float(OS.get_environment("PY"))))
		var dirs := [Vector2(1, 0), Vector2.ZERO, Vector2(0, 1), Vector2.ZERO, Vector2(-1, 0), Vector2.ZERO, Vector2(0, -1), Vector2.ZERO]
		if OS.get_environment("BAJA") != "":   # pruebas del escalón: baja, y luego intenta subir
			dirs = [Vector2(0, 1), Vector2(0, 1), Vector2.ZERO, Vector2(0, -1), Vector2(0, -1), Vector2.ZERO]
		var i := 0
		ctl.bot = true
		if OS.get_environment("SALVAJE") != "":   # prueba: un ánima salvaje viene hacia ti
			await m.wait(6.0)
			if fauna and not fauna.lista.is_empty():
				var c: Dictionary = fauna.lista[0]
				c.a.position = P.position + Vector2(Main.T.x * 2.5, 0)
				c.a.visible = true
				c.emboscada = false
				c.est = "carga"
				c.brava = true
		while is_instance_valid(self):
			if fauna and OS.get_environment("FAUNA") == "":   # sin salvajes que interrumpan la prueba
				for c in fauna.lista.duplicate():
					fauna.quitar(c)
				fauna.timer = 999.0
			if estado == "mundo" and vida and String(vida.escena.get("tipo", "")) == "escapada" and OS.get_environment("ATRAPA") != "":
				var an: Actor = vida.escena.an   # persigue al ánima que se escapó
				ctl.dir = (an.position - P.position).normalized()
				await m.wait(0.2)
				continue
			if estado == "mundo":
				ctl.dir = dirs[i % dirs.size()] * (1.0 if OS.get_environment("QUIETO") == "" else 0.0)
			await m.wait(1.6 if i % 2 == 0 else 3.0)
			i += 1
		return
	if OS.get_environment("BOT") == "puerta":   # prueba: entra y sale por una puerta caminando (fotos de la transición)
		await m.wait(1.5)
		if mapa == "pueblo_alba":
			P.at(Vector2(5.5, 10.9))
			await m.wait(0.5)
			ctl.dir = Vector2(0, -1)
		else:
			ctl.dir = Vector2(0, 1)
		await m.wait(3.0)
		ctl.dir = Vector2.ZERO
		return
	if OS.get_environment("BOT") == "mapa":   # prueba: la maqueta del mapa de la región
		for id in ["pueblo_alba", "ruta1", "villa_musgo", "ruta2", "bosque", "ciudad_roca", "puerto_marea"]:
			visitados[id] = true
		if OS.get_environment("CAP2") != "":
			flags["chapter1_done"] = true
		_abrir_menu()
		await m.wait(0.6)
		_menu._elegir_pausa("mapa")
		await m.wait(3.0)
		_menu._msel = "ciudad_roca"
		await m.wait(2.5)
		_menu._msel = "puerto_marea"
		await m.wait(2.5)
		m.get_tree().quit()
		return
	if OS.get_environment("BOT") == "captura":   # prueba: modo captura con la esfera en arco
		flags["got_starter"] = true
		mochila["esfera"] = 5
		_salvaje_ahora = true
		combate("rabin", 4, _centro_pasto(), null)
		await _esperar_estado("combate")
		ctl.bot = true
		await m.wait(1.0)
		ri.hp = int(ri.max * 0.15)
		ri.pensar = 99.0
		_atrapar()
		print("CAPTURA modo: ", _captura, " esferas ", _contar_esferas())
		for intento in 4:
			if estado != "combate" or not activo:
				break
			ctl.dir = Vector2(0.6, 0.2) if intento == 0 else Vector2.ZERO
			await m.wait(0.6)
			ctl.dir = Vector2.ZERO
			_boton("lanzar")
			var t0 := 0.0
			while t0 < 3.0:
				t0 += get_process_delta_time()
				# el primer intento se suelta mal a propósito (para ver el «¡Fallaste!»)
				var sobre: bool = ((ri.a.position - _punto_mira()) / Main.T).length() < 0.4
				if (intento == 0 and t0 > 0.15) or (intento > 0 and sobre):
					break
				await Engine.get_main_loop().process_frame
			_boton("lanzar_fin")
			await m.wait(4.5)
			print("CAPTURA intento ", intento, ": estado ", estado, " activo ", activo, " esferas ", _contar_esferas(), " equipo ", equipo.size())
		m.get_tree().quit()
		return
	if OS.get_environment("BOT") == "duori":   # prueba: el entrenador rival llama a su Dúo
		flags["got_starter"] = true
		_salvaje_ahora = false
		_g_rival = {"nombre": "Rival", "entrenador": {}}
		combate("burbujo", 8, _centro_pasto(), null)
		await _esperar_estado("combate")
		_entrenador = P   # cualquier persona: solo importa que sea un entrenador
		_cola = [["ignito", 8]]
		yo.invul = 99.0
		ri.pensar = 99.0
		_syn_ri = 100.0
		await m.wait(0.5)
		print("DUORI: ", not duo_ri.is_empty(), " ", duo_ri.get("nombre", ""), " syn_ri ", int(_syn_ri))
		await m.wait(6.0)
		print("DUORI tras 6 s: sigue ", not duo_ri.is_empty())
		await m.wait(3.0)
		print("DUORI tras 9 s: sigue ", not duo_ri.is_empty())
		m.get_tree().quit()
		return
	if OS.get_environment("BOT") == "extras" and _bot_ataque_hecho:
		m.get_tree().quit()
		return
	if OS.get_environment("BOT") == "extras":   # prueba: cargado, Arte, Dúo, furia, Hiperpoción y huir
		_bot_ataque_hecho = true
		flags["got_starter"] = true
		if equipo.size() < 2:
			equipo.append({"k": "ignito", "nivel": 8, "exp": 0, "hp": -1})
		_salvaje_ahora = true
		_alfa = true
		combate(OS.get_environment("RIVAL") if OS.get_environment("RIVAL") != "" else "burbujo", 8, _centro_pasto(), null)
		await _esperar_estado("combate")
		ctl.bot = true
		_con_carga = true
		await m.wait(1.5)
		ri.pensar = 99.0
		print("EXTRAS inicio: ri ", ri.hp, "/", ri.max, " syn ", int(_syn), " jefe ", _es_jefe(), " huir ", ctl.puede_huir)
		_boton("atq0")
		await m.wait(1.1)
		print("EXTRAS cargando: k ", ctl.carga_k, " chg ", _chg)
		_boton("atq0_fin")
		await m.wait(0.1)
		print("EXTRAS cargado: cm_ult ", yo.get("cm_ult", 0))
		await m.wait(1.5)
		print("EXTRAS tras cargado: ri ", ri.hp)
		_syn = 100.0
		var h0: int = ri.hp
		_boton("arte")
		await m.wait(2.0)
		print("EXTRAS arte: ri ", h0, " -> ", ri.hp, " syn ", int(_syn))
		ri.hp = ri.max
		ri.furia = false
		ri.pensar = 99.0
		yo.invul = 99.0
		_syn = 100.0
		_boton("duo")
		await m.wait(0.3)
		print("EXTRAS duo: ", not duo.is_empty(), " usos ", _duo_usos, "/", _duo_max())
		await m.wait(5.0)
		print("EXTRAS duo tras 5 s: ri ", ri.hp, "/", ri.max)
		print("EXTRAS duo sigue: ", not duo.is_empty())
		await m.wait(1.0)
		ri.hp = int(ri.max * 0.2)
		_pociones_ri = 1
		ri.busy = 0.0
		await m.wait(0.5)
		print("EXTRAS pocion: ri ", ri.hp, "/", ri.max, " quedan ", _pociones_ri)
		yo.invul = 0.0
		yo.hp = yo.max
		ri.pensar = 99.0
		await m.wait(7.0)
		ri.pensar = 99.0
		print("EXTRAS furia: ", ri.get("furia", false), " yo ", yo.hp, "/", yo.max)
		yo.hp = yo.max
		var intentos := 0
		while estado == "combate" and intentos < 8:
			yo.busy = 0.0
			_boton("huir")
			intentos += 1
			await m.wait(1.2)
		await m.wait(2.0)
		print("EXTRAS huir: intentos ", intentos, " estado ", estado, " hp guardado ", equipo[0].hp)
		m.get_tree().quit()
		return
	if OS.get_environment("BOT") == "ataque" and _bot_ataque_hecho:   # perdió y volvió a casa: termina
		await m.wait(3.0)
		m.get_tree().quit()
		return
	if OS.get_environment("BOT") == "ataque" and not _bot_ataque_hecho:   # un combate corto para ver poses y tamaños (video)
		_bot_ataque_hecho = true   # una sola vez: si pierde y vuelve a casa, no empieza otro
		flags["got_starter"] = true
		var rv := OS.get_environment("RIVAL")
		_salvaje_ahora = true
		_alfa = OS.get_environment("ALFA") != ""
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
				await Engine.get_main_loop().process_frame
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
			await Engine.get_main_loop().process_frame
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
## BOT=historia: juega trozos de la historia en el mapa donde empieza (lab, gym1, tienda_musgo, centro_musgo)
func _bot_historia() -> void:
	await m.wait(1.5)
	var fotos := OS.get_environment("FOTOS")
	var foto := func(n: String):
		if fotos != "":
			m.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [fotos, n])
	var hablar_con := func(id: String):
		var g := _g(id)
		var a: Actor = m.A.get(id)
		P.at(a.position / Main.T + Vector2(0, 1.0))
		P.face("espalda")
		_hablar({"tipo": "persona", "g": g, "a": a})
	match mapa:
		"lab":
			print("historia: got_starter=", flags.get("got_starter", false), " comp visible=", comp.visible)
			hablar_con.call("prof")
			await m.wait(6.0)
			foto.call("lab_1")
			await _avanzar_dialogos("combate")
			foto.call("lab_2")
			await _pelear_bot()
			await _avanzar_dialogos("mundo")
			foto.call("lab_3")
			print("historia: got_starter=", flags.get("got_starter", false), " got_dex=", flags.get("got_dex", false),
				" rival1_left=", flags.get("rival1_left", false), " esferas=", mochila.get("esfera", 0), " comp visible=", comp.visible, " estado=", estado)
			print("historia: objetivo=", objetivo())
		"gym1":
			nivel_yo = int(OS.get_environment("NIVEL")) if OS.get_environment("NIVEL") != "" else 20
			flags["got_starter"] = true
			hablar_con.call("vm_leader" if _g("vm_leader").size() > 0 else _lider_id())
			await _avanzar_dialogos("combate")
			foto.call("gym_1")
			while estado != "mundo" and is_inside_tree():
				await _pelear_bot()
				await _avanzar_dialogos("mundo")
				if estado == "combate":
					continue
				break
			foto.call("gym_2")
			print("historia: badge1=", flags.get("badge1", false), " medallas=", medallas(), " amuleto=", mochila.get("amuleto_planta", 0), " dinero=", dinero, " mapa=", mapa, " estado=", estado)
		"ruta2":   # recolección: tres puntos, y al volver a intentarlo ya no hay
			flags["got_starter"] = true
			var i := 0
			for n in Recoleccion.nodos(mapa):
				P.at(Vector2(n[0] - 0.35, n[1] + 0.55))
				P.face("lado")
				await m.wait(0.5)
				var c := _que_hay_cerca()
				print("recoleccion: cerca de ", n, " -> ", c.get("tipo", ""))
				if i == 0:
					foto.call("recoleccion_1")
				_hablar(c)
				await _avanzar_dialogos("mundo")
				if i == 0:
					foto.call("recoleccion_2")
					_hablar(_que_hay_cerca())
					await _avanzar_dialogos("mundo")
				i += 1
			print("recoleccion: mochila=", mochila, " nodos=", nodos_rec, " reloj=", Reloj.dia, " ", Reloj.texto())
		"villa_musgo":   # misiones: ofrecer, marcas, cumplir y cobrar
			flags["got_starter"] = true
			flags["badge1"] = true
			marcas()
			print("misiones: marca pintora=", m.A.vm_artist.marca, " anciana=", m.A.vm_old.marca)
			hablar_con.call("vm_artist")
			await m.wait(8.0)
			foto.call("mision_1")
			await _avanzar_dialogos("mundo")
			marcas()
			print("misiones: estado=", misiones, " marca pintora=", m.A.vm_artist.marca)
			_abrir_menu()
			await m.wait(0.4)
			_menu._elegir_pausa("misiones")
			await m.wait(0.6)
			foto.call("mision_2")
			_menu._cerrar()
			await m.wait(0.5)
			stats["grietas"] = 1
			marcas()
			print("misiones: cumplida -> marca pintora=", m.A.vm_artist.marca)
			await m.wait(0.6)
			foto.call("mision_3")
			var d0 := dinero
			hablar_con.call("vm_artist")
			await _avanzar_dialogos("mundo")
			print("misiones: cobrada estado=", misiones, " dinero ", d0, " -> ", dinero, " llave=", mochila.get("llave_esencia", 0))
		"tienda_musgo":
			var d0 := dinero
			var mn := Menu.new()
			ctl.get_parent().add_child(mn)
			mn.abrir_tienda(self, Historia._js_shops().musgo)
			await m.wait(0.8)
			foto.call("tienda_1")
			mn._comprar("esfera")
			mn._comprar("pocion")
			mn._vender = true
			mn._comprar("pocion")
			await m.wait(0.5)
			foto.call("tienda_2")
			print("historia: tienda dinero ", d0, " -> ", dinero, " esferas=", mochila.get("esfera", 0), " pociones=", mochila.get("pocion", 0))
			mn._cerrar()
		"centro_musgo":
			for k in ["rabin", "pipio", "larvita", "hongui", "semillin", "voltin"]:
				equipo.append({"k": k, "nivel": 5, "exp": 0, "hp": -1})
			var mn := Menu.new()
			ctl.get_parent().add_child(mn)
			mn.abrir_pc(self)
			await m.wait(0.8)
			mn._pc_mover(true, 2)
			mn._pc_mover(true, 0)
			await m.wait(0.5)
			foto.call("pc_1")
			print("historia: pc equipo=", equipo.size(), " caja=", caja.size(), " primero=", inicial, " comp=", comp.anima if "anima" in comp else "")
			mn._cerrar()
			await m.wait(0.5)
			hablar_con.call(_g_guion("nurse"))
			await _avanzar_dialogos("mundo")
			print("historia: enfermera ultima_cura=", flags.get("ultima_cura", ""))
			mochila["mineral"] = 5
			mochila["baya"] = 4
			hablar_con.call(_g_guion("taller"))
			for _i in 60:
				if estado == "menu":
					break
				await m.wait(0.5)
			await m.wait(0.6)
			var mn2: Menu = null
			for ch in ctl.get_parent().get_children():
				if ch is Menu:
					mn2 = ch
			if mn2:
				mn2._rsel = 0
				Recoleccion.fabricar(self, Recoleccion.RECETAS[0])
				Recoleccion.fabricar(self, Recoleccion.RECETAS[5])
				await m.wait(0.5)
				foto.call("taller")
				mn2._cerrar()
			await _avanzar_dialogos("mundo")
			print("taller: esferas=", mochila.get("esfera", 0), " pociones=", mochila.get("pocion", 0), " mineral=", mochila.get("mineral", 0), " baya=", mochila.get("baya", 0))
		"ciudad_roca":   # altar de quimeras: receta oculta, revelada, lista y fusión
			flags["got_starter"] = true
			var f: Dictionary = Quimeras.FUSIONES[0]
			var ea: String = Quimeras.esp(f.a).evo.to
			var eb: String = Quimeras.esp(f.b).evo.to
			equipo = [{"k": ea, "nivel": 30, "exp": 0, "hp": -1, "vinculo": 130}, {"k": eb, "nivel": 29, "exp": 0, "hp": -1, "vinculo": 125}, {"k": "rabin", "nivel": 10, "exp": 0, "hp": -1}]
			poner_primero_forzado()
			hablar_con.call("cr_altar")
			for _i in 80:
				if estado == "menu":
					break
				await m.wait(0.5)
			await m.wait(0.8)
			var mn3: Menu = null
			for ch in ctl.get_parent().get_children():
				if ch is Menu:
					mn3 = ch
			if mn3:
				mn3._fsel = 0
				foto.call("altar_1")
				mochila[f.item] = 1
				await m.wait(0.6)
				foto.call("altar_2")
				mn3._fusionar(f)
				await m.wait(0.8)
				foto.call("altar_3")
				mn3._cerrar()
			await _avanzar_dialogos("mundo")
			print("altar: equipo=", equipo.map(func(e): return [e.k, e.nivel, e.get("vinculo", 0)]), " cat=", mochila.get(f.item, 0), " inicial=", inicial)
		_:   # cualquier otro mapa: foto a la hora y con el clima pedidos (HORA=20 CLIMA=lluvia)
			flags["got_starter"] = true
			comp.visible = true
			comp.faded = false
			await m.wait(3.5)
			print("vista: hora=", Reloj.texto(), " clima=", Reloj.clima_en(m.L), " salvajes=", salvajes_ahora().map(func(s): return s[0]))
			foto.call("vista_%s_%s" % [mapa, OS.get_environment("CLIMA") if OS.get_environment("CLIMA") != "" else OS.get_environment("HORA")])
			if OS.get_environment("CODICE") != "":
				for k in ["rabin", "pipio", "umbrin", "voltin"]:
					vistos[k] = true
				flags["atrapado_rabin"] = true
				_abrir_menu()
				await m.wait(0.4)
				_menu._elegir_pausa("codice")
				_menu._csel = 0
				await m.wait(0.8)
				foto.call("codice_1")
				_menu._csel = 1
				_menu._cpag = 0
				for i in Menu.ESPECIES.size():
					if Menu.ESPECIES[i].key == "rabin":
						_menu._csel = i
						_menu._cpag = i / 15
				await m.wait(0.6)
				foto.call("codice_2")
				_menu._cerrar()
				await m.wait(0.5)
				_abrir_menu()
				await m.wait(0.5)
				foto.call("pausa")
				visitados["villa_musgo"] = true
				flags["badge1"] = true
				_menu._elegir_pausa("mapa")
				_menu._msel = "villa_musgo"
				await m.wait(0.6)
				foto.call("mapa_region")
				_menu.j._tras_menu = "viajar:villa_musgo"
				_menu._cerrar()
				await m.wait(6.0)
				print("viaje: mapa=", mapa, " pos=", P.position / Main.T, " visitados=", visitados)
				foto.call("viaje")
	await m.wait(1.0)
	m.get_tree().quit()

## recorre una Grieta Ánima entera: entra desde el bosque, pelea con un alfa, baja los tres pisos,
## vence al alfa colosal, mira el botín y la pantalla de equipo y sale por el portal
func _bot_grieta() -> void:
	await m.wait(1.5)
	var fotos := OS.get_environment("FOTOS")
	var foto := func(n: String):
		if fotos != "":
			m.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [fotos, n])
	flags["got_starter"] = true
	flags["badge1"] = true
	if mapa != "dng" and int(stats.get("grietas", 0)) > 0:
		print("grieta: de vuelta en ", mapa, " en ", P.position / Main.T, " grietas=", stats.get("grietas", 0), " piedra=", mochila.get("piedra_retorno", 0),
			" bolsa=", gear.bolsa.size(), " equipado=", gear.eq.keys(), " flags dng=", flags.keys().filter(func(k): return String(k).begins_with("dng_")))
		foto.call("z_vuelta")
		await m.wait(0.5)
		m.get_tree().quit()
		return
	if mapa != "dng":
		nivel_yo = int(OS.get_environment("NIVEL")) if OS.get_environment("NIVEL") != "" else 24
		if equipo.size() < 3:
			equipo.append({"k": "guijin", "nivel": 20, "exp": 0, "hp": -1})
			equipo.append({"k": "psiqui", "nivel": 21, "exp": 0, "hp": -1})
		if OS.get_environment("TEMA") != "":
			flags["badge2"] = true
			await entrar_grieta(OS.get_environment("TEMA"))
			return
		P.at(Vector2(9.5, 6.7))
		P.face("espalda")
		var c := _que_hay_cerca()
		print("grieta: cerca de la grieta -> ", c)
		_hablar(c)
		await m.wait(4.0)
		foto.call("a_entrada")
		return
	var G: Dictionary = Config.grieta
	print("grieta: piso ", G.piso, " (", m.L.nombre, ") inicio ", m.L.inicio, " lejos ", m.L.lejos, " cofres ", m.L.objetos.size(), " salvajes ", m.L.salvajes.size())
	await m.wait(2.5)
	foto.call("b_piso%d" % int(G.piso))
	if int(G.piso) == 1:   # un alfa salvaje
		var sv: Array = m.L.salvajes[0]
		_alfa = true
		_salvaje_ahora = true
		_g_rival = {}
		_cola = []
		var ms0: int = int(mochila.get("esfera", 0))
		combate(sv[0], int(sv[2]) + 6, _centro_pasto(), null)
		await _esperar_estado("combate")
		await m.wait(1.0)
		foto.call("c_alfa")
		await _pelear_bot()
		await _avanzar_dialogos("mundo")
		print("grieta: alfa terminado, equipo=", equipo.size(), " esferas ", ms0, "->", mochila.get("esfera", 0), " bolsa=", gear.bolsa.size())
		# un cofre
		if not m.L.objetos.is_empty():
			var o: Dictionary = m.L.objetos[0]
			P.at(Vector2(o.x, o.y))
			_hablar({"tipo": "objeto", "o": o})
			await _avanzar_dialogos("mundo")
			print("grieta: cofre ", o.item, " x", o.n, " -> ", mochila.get(o.item, 0))
	if int(G.piso) < 3:
		var f: Vector2 = Vector2(m.L.lejos[0], m.L.lejos[1])
		for d in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
			if _libre(f + d):
				P.at(f + d)
				break
		await m.wait(0.3)
		await _ir(f, 3.0)
		return   # el disparador lleva al piso siguiente (y el bot sigue allí)
	# fondo: el alfa colosal
	var jefe: Actor = m.A.get("dng_boss")
	P.at(jefe.position / Main.T + Vector2(0, 1.4))
	P.face("espalda")
	await m.wait(1.0)
	foto.call("d_jefe")
	for k in ORDEN_ESFERAS:   # se le vence peleando, sin atraparlo
		mochila.erase(k)
	nivel_yo = maxi(nivel_yo, 40)
	_hablar({"tipo": "persona", "g": _g("dng_boss"), "a": jefe})
	await _avanzar_dialogos("combate")
	await m.wait(1.5)
	foto.call("e_jefe_pelea")
	await _pelear_bot()
	var t := 0.0
	while estado != "mundo" and t < 40.0:
		m.ui.avanzar()
		await m.wait(0.5)
		t += 0.5
		if estado == "combate":
			await _pelear_bot()
	foto.call("f_portal")
	print("grieta: jefe vencido=", flags.get("dng_boss_%d" % (int(G.semilla) + 303), false), " grietas=", stats.get("grietas", 0), " bolsa=", gear.bolsa.size(), " mochila=", mochila)
	# equipa lo mejor de la bolsa y abre la pantalla de equipo
	_abrir_menu()
	await m.wait(0.5)
	_menu._elegir_pausa("gear")
	if not gear.bolsa.is_empty():
		_menu._gequipar(0)
	await m.wait(0.8)
	foto.call("g_equipo")
	_menu._cerrar()
	await m.wait(0.6)
	_armar_yo()
	print("grieta: con equipo atk=%.2f def=%.2f max=%d velx=%.2f" % [yo.atk, yo.def, yo.max, yo.velx])
	# al portal
	var pj: Vector2 = jefe.position / Main.T
	P.at(pj + Vector2(0, 1.0))
	await m.wait(0.3)
	await _ir(Vector2(floor(pj.x) + 0.5, floor(pj.y) + 0.5), 3.0)

# ---------------------------------------------------------------- recorrido de prueba
## Recorre solo las mecánicas del juego (misiones, recolección, noche y lluvia, un alfa, taller,
## menús, una grieta con su jefe, niebla y el altar de quimeras) y al final muestra los FPS de
## cada parte. Se abre desde «Recorrido de prueba» en la pantalla de inicio; usa su propia partida.
func _fase(n: int, titulo: String, fase: String) -> void:
	if m.medidor:
		m.medidor.fase = fase
	m.ui.title = {"t": 0.0, "dur": 2.6, "lines": ["%d · %s" % [n, titulo.to_upper()], "", "Recorrido de prueba · mide los FPS de cada parte"]}
	await m.wait(2.2)

func _seguir_recorrido(a: String, llegada: Array) -> void:
	Config.recorrido_paso += 1
	guardar()
	await cambiar_mapa(a, llegada)

## camina un poco en cada dirección; si salta un salvaje, lo pelea y sigue
func _pasear_rec(dirs: Array) -> void:
	ctl.bot = true
	for d in dirs:
		ctl.dir = d
		await m.wait(1.4)
		if estado != "mundo":
			ctl.dir = Vector2.ZERO
			await _esperar_estado("combate")
			await _pelear_bot()
			await _avanzar_dialogos("mundo")
	ctl.dir = Vector2.ZERO
	await m.wait(0.3)

func _recorrido() -> void:
	await m.wait(1.2)
	var paso := Config.recorrido_paso
	print("recorrido: paso ", paso, " en ", mapa)
	match paso:
		0:   # Villa Musgo: misiones
			flags.merge({"got_starter": true, "got_dex": true, "badge1": true, "badge2": true, "met_prof": true}, true)
			nivel_yo = 30
			equipo = [{"k": inicial, "nivel": 30, "exp": 0, "hp": -1, "vinculo": 90},
				{"k": "fogarzo", "nivel": 30, "exp": 0, "hp": -1, "vinculo": 130}, {"k": "aleton", "nivel": 29, "exp": 0, "hp": -1, "vinculo": 125}]
			mochila["esfera"] = 10
			Reloj.t = 10.0 * 60.0
			Reloj.clima = "despejado"
			aplicar_hora()
			marcas()
			await _fase(1, "Misiones", "misiones")
			var a: Actor = m.A.get("vm_artist")
			if a:
				var pa: Vector2 = a.position / Main.T
				P.at(pa + Vector2(0, 3.0))
				await m.wait(0.6)
				await _ir(pa + Vector2(0, 1.0), 4.0)
				P.face("espalda")
				_hablar({"tipo": "persona", "g": _g("vm_artist"), "a": a})
				await _avanzar_dialogos("mundo")
			marcas()
			await m.wait(1.0)
			await _seguir_recorrido("ruta2", [37.65, 6.55, "lado"])
		1:   # Ruta 2: recolección
			await _fase(2, "Recolección", "recolección")
			var i := 0
			for n in Recoleccion.nodos(mapa):
				if i >= 2:
					break
				await _ir(Vector2(n[0] - 0.35, n[1] + 0.55), 7.0)
				P.face("lado")
				_hablar(_que_hay_cerca())
				await _avanzar_dialogos("mundo")
				i += 1
			Reloj.t = 21.5 * 60.0
			Reloj.clima = "lluvia"
			await _seguir_recorrido("ruta1", Region.llegada("ruta1"))
		2:   # Ruta 1 de noche, con lluvia: un alfa salvaje
			await _fase(3, "Noche, lluvia y un alfa", "noche y lluvia")
			await _pasear_rec([Vector2(0, -1)])
			var lista := salvajes_ahora()
			var sv: Array = lista[0] if not lista.is_empty() else ["rabin", 3, 5, 1]
			_alfa = true
			_salvaje_ahora = true
			_g_rival = {}
			_cola = []
			if m.medidor:
				m.medidor.fase = "combate con alfa"
			for k in ORDEN_ESFERAS:   # se pelea hasta el final (sin atraparlo)
				mochila.erase(k)
			combate(sv[0], int(sv[2]) + 8, _centro_pasto(), null)
			await _esperar_estado("combate")
			await _pelear_bot()
			await _avanzar_dialogos("mundo")
			mochila["esfera"] = 10
			Reloj.t = 11.0 * 60.0
			Reloj.clima = "despejado"
			await _seguir_recorrido("centro_musgo", [6.5, 8.7, "espalda"])
		3:   # Centro: taller y pantallas del menú
			await _fase(4, "Taller y menús", "taller y menús")
			mochila["mineral"] = 4
			mochila["baya"] = 4
			var ta := _g_guion("taller")
			if ta != "":
				var at: Actor = m.A.get(ta)
				P.at(at.position / Main.T + Vector2(0, 1.0))
				P.face("espalda")
				_hablar({"tipo": "persona", "g": _g(ta), "a": at})
				for _i in 60:
					if estado == "menu":
						break
					if m.ui.dlg_on:
						_boton("a")
					await m.wait(0.5)
				await m.wait(0.8)
				for ch in ctl.get_parent().get_children():
					if ch is Menu:
						Recoleccion.fabricar(self, Recoleccion.RECETAS[0])
						await m.wait(1.2)
						Recoleccion.fabricar(self, Recoleccion.RECETAS[5])
						await m.wait(1.2)
						ch._cerrar()
				await _avanzar_dialogos("mundo")
			for pant in ["codice", "mapa", "gear", "misiones", "equipo"]:
				_abrir_menu()
				await m.wait(0.6)
				_menu._elegir_pausa(pant)
				await m.wait(1.8)
				_menu._cerrar()
				await m.wait(0.5)
			Config.recorrido_paso += 1
			guardar()
			await entrar_grieta("bosque")
		4:   # Grieta, piso 1
			await _fase(5, "Grieta Ánima", "grieta")
			await _pasear_rec([Vector2(0, -1), Vector2(1, 0), Vector2(0, 1)])
			Config.recorrido_paso += 1
			Config.grieta.piso = 3
			await ir_piso("")
		5:   # Grieta, fondo: el alfa colosal
			await _fase(6, "Jefe de la grieta", "jefe de grieta")
			var jefe: Actor = m.A.get("dng_boss")
			if jefe:
				P.at(jefe.position / Main.T + Vector2(0, 3.2))
				await m.wait(0.6)
				await _ir(jefe.position / Main.T + Vector2(0, 1.6), 3.0)
				P.face("espalda")
				for k in ORDEN_ESFERAS:
					mochila.erase(k)
				nivel_yo = maxi(nivel_yo, 40)
				_hablar({"tipo": "persona", "g": _g("dng_boss"), "a": jefe})
				await _avanzar_dialogos("combate")
				await _pelear_bot()
				var t := 0.0
				while estado != "mundo" and t < 40.0:
					m.ui.avanzar()
					await m.wait(0.5)
					t += 0.5
					if estado == "combate":
						await _pelear_bot()
				mochila["esfera"] = 10
				Config.recorrido_paso += 1
				guardar()
				var pj: Vector2 = jefe.position / Main.T
				P.at(pj + Vector2(0, 1.2))
				await m.wait(0.5)
				await _ir(Vector2(floor(pj.x) + 0.5, floor(pj.y) + 0.5), 4.0)   # el portal te saca
				if mapa == "dng" and is_inside_tree():
					await salir_grieta("")
			else:
				Config.recorrido_paso += 1
				await salir_grieta("")
		6:   # de vuelta en el Centro: al bosque con niebla
			Reloj.t = 9.0 * 60.0
			Reloj.clima = "nublado"
			await m.wait(0.5)
			await _seguir_recorrido("bosque", Region.llegada("bosque"))
		7:   # Bosque con niebla
			await _fase(7, "Niebla en el bosque", "niebla")
			await _pasear_rec([Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0)])
			Reloj.clima = "despejado"
			await _seguir_recorrido("ciudad_roca", Region.llegada("ciudad_roca"))
		8:   # Ciudad Roca: altar de quimeras
			await _fase(8, "Altar de quimeras", "altar")
			var f: Dictionary = Quimeras.FUSIONES[0]
			mochila[f.item] = 1
			var al: Actor = m.A.get("cr_altar")
			if al:
				P.at(al.position / Main.T + Vector2(0, 2.6))
				await m.wait(0.6)
				await _ir(al.position / Main.T + Vector2(0, 1.0), 4.0)
				P.face("espalda")
				_hablar({"tipo": "persona", "g": _g("cr_altar"), "a": al})
				for _i in 80:
					if estado == "menu":
						break
					if m.ui.dlg_on:
						_boton("a")
					await m.wait(0.5)
				await m.wait(1.5)
				for ch in ctl.get_parent().get_children():
					if ch is Menu:
						ch._fusionar(f)
						await m.wait(3.0)
						ch._cerrar()
				await _avanzar_dialogos("mundo")
			await m.wait(1.0)
			print("recorrido: fin. equipo=", equipo.map(func(e): return e.k))
			if m.medidor:
				print("RESUMEN ", m.medidor.resumen(), " POR_PARTE ", m.medidor.por_fase, " DIBUJOS ", m.medidor.dibujos_por_parte())
				if OS.get_environment("GRABANDO") != "":
					var dp: Array = m.medidor.dibujos_por_parte()
					m.ui.title = {"t": 0.0, "dur": 9.0, "lines": ["FIN DEL RECORRIDO", "Dibujos por cuadro en cada parte:", " · ".join(dp.slice(0, 4)), " · ".join(dp.slice(4))]}
					await m.wait(8.0)
				else:
					m.medidor.mostrar_resumen()
			Config.recorrido = false   # la partida normal vuelve a guardar en su archivo
			Config.recorrido_paso = 0
			if OS.get_environment("BOT") != "":
				await m.wait(6.0)
				m.get_tree().quit()

## BOT=pantallas: arma una partida avanzada y saca una foto de cada pantalla (FOTOS=carpeta)
func _bot_pantallas() -> void:
	var dir := OS.get_environment("FOTOS")
	var solo := OS.get_environment("SOLO")   # SOLO=mapa,codice: solo esas
	var foto := func(n: String):
		await m.wait(0.9)
		if dir != "":
			m.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])
	flags.merge({"got_starter": true, "got_dex": true, "badge1": true, "badge2": true, "badge3": true, "met_prof": true, "medalla_raiz": true}, true)
	equipo = [{"k": inicial, "nivel": 24, "exp": 100, "hp": -1, "vinculo": 140},
		{"k": "fogarzo", "nivel": 22, "exp": 0, "hp": 30, "vinculo": 90}, {"k": "aleton", "nivel": 21, "exp": 0, "hp": -1},
		{"k": "semillin", "nivel": 12, "exp": 0, "hp": 0}, {"k": "voltin", "nivel": 18, "exp": 0, "hp": -1}, {"k": "guijin", "nivel": 20, "exp": 0, "hp": -1}]
	caja = [{"k": "rabin", "nivel": 5, "exp": 0, "hp": -1}, {"k": "pipio", "nivel": 7, "exp": 0, "hp": -1}]
	mochila = {"pocion": 5, "superpocion": 2, "esfera": 12, "superesfera": 3, "baya": 6, "mineral": 4, "hongo_seco": 2, "piedra_retorno": 1, "caramelo": 1, "repelente": 2}
	dinero = 12450
	for k in ["rabin", "pipio", "larvita", "hongui", "semillin", "voltin", "guijin", "aleton", "fogarzo", inicial, "umbrin", "burbujo"]:
		vistos[k] = true
	for k in ["rabin", "pipio", "semillin", "voltin", "guijin", "aleton", "fogarzo", inicial]:
		flags["atrapado_" + k] = true
	for v in ["pueblo_alba", "villa_musgo", "ciudad_roca", "ruta1", "ruta2", "ruta3", "bosque"]:
		visitados[v] = true
	misiones = {"q_grieta": "active", "q_bayas": "done", "q_hierba": "active"}
	if gear.bolsa.is_empty():
		for i in 4:
			gear.bolsa.append(Botin.al_azar(20 + i * 3, 0.5, i, int(gear.sig) + i))
		gear.sig = int(gear.sig) + 4
	if gear.eq.is_empty():   # una pieza puesta, para ver cómo se muestra
		var pz: Dictionary = gear.bolsa[1]
		gear.eq[pz.slot] = pz
		gear.bolsa.remove_at(1)
	await m.wait(1.5)
	var pants := ["pausa", "equipo", "ficha", "mochila", "gear", "misiones", "codice", "mapa", "tarjeta"]
	for p in pants:
		if solo != "" and not p in solo.split(","):
			continue
		_abrir_menu()
		await m.wait(0.4)
		if p == "ficha":
			_menu._sel = 0
			_menu.pant = "ficha"
		elif p != "pausa":
			_menu._elegir_pausa(p)
		await foto.call(p)
		if p in ["codice", "mapa", "mochila", "equipo", "ficha", "gear"]:   # otra foto con otra selección
			_menu._input_fake_mover()
			await foto.call(p + "_2")
		if p == "ficha":
			_menu._input_fake_mover()
			await foto.call(p + "_3")
		_menu._cerrar()
		await m.wait(0.5)
	if solo == "" or "constelacion" in solo.split(","):
		_abrir_menu()
		await m.wait(0.4)
		_menu.abrir_constelacion()
		await foto.call("constelacion")
		if _menu._const:
			var cst = _menu._const
			for vez in 4:   # activa algunos nodos para ver cómo lucen
				for n in cst.B.nodes:
					if cst._estado(n) == "ok":
						cst.elegir(n.id)
						cst.activar_elegido()
						await m.wait(0.5)
						break
			await foto.call("constelacion_act")
			_menu._const._mover(1, 0)
			await foto.call("constelacion_2")
			_menu._const._atras()
		await m.wait(0.6)
		if _menu:
			_menu._cerrar()
		await m.wait(0.5)
	for q in ["tienda", "taller", "altar", "pc"]:
		if solo != "" and not q in solo.split(","):
			continue
		Historia.abrir_menu(self, q, ["pocion", "superpocion", "esfera", "superesfera", "repelente"])
		await foto.call(q)
		for ch in ctl.get_parent().get_children():
			if ch is Menu:
				ch._cerrar()
		await m.wait(0.6)
	print("pantallas: listo")
	m.get_tree().quit()

func _lider_id() -> String:
	for g in m.L.get("gente", []):
		if String(g.get("guion", "")).begins_with("leader"):
			return g.id
	return ""

func _g_guion(gn: String) -> String:
	for g in m.L.get("gente", []):
		if g.get("guion", "") == gn:
			return g.id
	return ""

## BOT=todos: pasa por los 51 mapas, saca una foto de cada uno y camina un poco (busca errores)
func _bot_todos() -> void:
	var ids: Array = []
	for f in DirAccess.get_files_at("res://datos/mapas"):
		if f.ends_with(".json"):
			ids.append(f.get_basename())
	ids.sort()
	var dir := OS.get_environment("FOTOS")
	await m.wait(1.2)
	var img: Image = m.get_viewport().get_texture().get_image()
	if dir != "":
		img.save_png("%s/%s.png" % [dir, mapa])
	# camina en las 4 direcciones un rato (choques, pasto, salidas)
	var antes := mapa
	for d in [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]:
		ctl.dir = d
		await m.wait(0.5)
		if estado != "mundo":
			break
	ctl.dir = Vector2.ZERO
	if dir != "" and estado == "mundo" and mapa == antes:
		m.get_viewport().get_texture().get_image().save_png("%s/%s_b.png" % [dir, mapa])
	print("todos: ", mapa, " ok, gente ", m.L.get("gente", []).size(), " estado ", estado)
	var i := ids.find(mapa) + 1
	if i >= ids.size() or i == 0 or OS.get_environment("SOLO") != "":
		print("todos: fin")
		m.get_tree().quit()
		return
	var sig: String = ids[i]
	var L2: Dictionary = Arte.json("res://datos/mapas/%s.json" % sig)
	var ll := [L2.w / 2.0, L2.h / 2.0, "frente"]
	for otro in ids:   # la llegada está en las salidas de los otros mapas que llevan a este
		for s2 in Arte.json("res://datos/mapas/%s.json" % otro).get("salidas", []):
			if s2.get("a", "") == sig and s2.has("llegada"):
				ll = s2.llegada
	var d := estado_dict()
	d.mapa = sig
	d.pos = ll
	Partida.escribir(d)
	Config.mapa = sig
	Config.llegada = ll
	Config.modo = "jugar"
	Config.iniciado = true
	m.get_tree().change_scene_to_file("res://escenas/main.tscn")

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
		await Engine.get_main_loop().process_frame
		t += get_process_delta_time()
