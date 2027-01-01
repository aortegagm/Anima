class_name Historia
## Los guiones de la historia (js/story.js y js/chapter2.js): enfermeras, mamá, líderes, regalos,
## legendarios… Cada uno devuelve true si el diálogo se cierra normal, false si ya pasó a otra cosa
## (un combate, otro mapa).

const LIDERES := [
	["Hiedra", [["semillin", 9], ["hongui", 10], ["hojardo", 12]],
		["Bienvenido al Gimnasio Musgo. Soy Hiedra.", "Mis ánimas crecen despacio, pero sus raíces son profundas.", "¡Veamos si tienes la paciencia de un verdadero entrenador!"],
		["Has florecido ante mis ojos...", "Te has ganado la MEDALLA RAÍZ."], "amuleto_planta",
		"Mi trabajador moverá el árbol caído de la Ruta 2. ¡El camino al este está libre!"],
	["Bruna", [["guijin", 17], ["escarabron", 18], ["pedrusco", 19]],
		["¡Ja! ¡Otro aspirante! Soy Bruna, la roca inquebrantable de esta ciudad.", "Mis ánimas son duras como el granito. ¿Tus ataques podrán siquiera rasguñarlas?", "¡Demuéstramelo!"],
		["¡Increíble! ¡Me has hecho añicos!", "Toma la MEDALLA PEÑA. Te la has ganado."], "amuleto_roca",
		"Con mi medalla, el guardia de la salida este te dejará pasar a la Ruta 3."],
	["Nerón", [["aleton", 25], ["dinamo", 25], ["murcin", 25], ["tifonar", 26], ["marolo", 28]],
		["¡Ahoy! Soy el Capitán Nerón.", "Cuarenta años navegando me enseñaron que el mar no perdona... ¡y yo tampoco!", "¡Prepárate para la tormenta!"],
		["¡Por todos los mares! ¡Me has hundido!", "Llévate la MEDALLA OLEAJE, grumete."], "amuleto_agua",
		"Ahora puedes acceder al muelle. Creo que alguien te espera allí."],
	["Ascua", [["fogarzo", 29], ["basaltor", 30], ["eclipsor", 30], ["solarix", 31], ["magmaurio", 33]],
		["¡JA! ¡Por fin alguien con agallas! Soy Ascua.", "¡En mi gimnasio no hay sitio para la duda: se ataca y punto!", "¡Que arda la arena!"],
		["¡Uf! ¡Me has apagado!", "Te ganaste la MEDALLA ASCUA. ¡Con ella, Iluminar te alumbrará en las grutas!"], "amuleto_fuego",
		"Si llevas un ánima de Fuego o Eléctrica, las cuevas oscuras dejarán de darte miedo. Sigue al oeste, al Pico Céfiro."],
	["Brisa", [["nimbo", 34], ["liebron", 34], ["tifonar", 35], ["tormentor", 35], ["cefireo", 37]],
		["Bienvenido a la cima. Soy Brisa.", "El viento no se puede atrapar... ¿podrás tocarme siquiera?"],
		["El viento ha cambiado de dirección...", "Toma la MEDALLA CÉFIRO."], "amuleto_viento",
		"¿Notas que el sol se apaga a mediodía? Son eclipses. El Equipo Eclipse está detrás. Cruza el lago de la Ruta 6, al sur."],
	["Selene", [["mentalis", 37], ["tesloria", 38], ["nubaria", 38], ["kinesio", 39], ["oniria", 41]],
		["Te esperaba. Soy Selene.", "He visto mil combates en mi mente. En todos, tú pierdes.", "Demuéstrame que el futuro puede cambiar."],
		["Ninguna de mis visiones era así...", "La MEDALLA AURORA es tuya. Ahora podrás entrar en la Torre Eclipse."], "amuleto_mente",
		"Nyx está en lo alto de la torre. Ten cuidado: su ánima cambia cuando se enfurece."],
]

const CONSEJOS := {
	"gym1": ["¡Hola, aspirante! La líder Hiedra usa ánimas de PLANTA.", "El Fuego, el Viento y los Bichos son eficaces contra ellas.", "Sus Esporas aturden: cuando veas el círculo rojo en el suelo, ¡apártate!"],
	"gym2": ["La líder Bruna usa ánimas de ROCA, muy resistentes.", "El Agua y la Planta las rompen con facilidad.", "Sus avalanchas caen donde estás: ¡no te quedes quieto!"],
	"gym3": ["El Capitán Nerón domina el AGUA y la ELECTRICIDAD.", "La Planta resiste ambos tipos. ¡La Roca también aguanta bien la electricidad!", "Sus rayos son largos y rectos: ¡esquiva hacia los lados!"],
	"gym4": ["Ascua usa FUEGO y ataca sin parar.", "El Agua y la Roca la frenan. ¡Muévete siempre!"],
	"gym5": ["Brisa usa ánimas de VIENTO, muy rápidas.", "La Roca y lo Eléctrico les hacen mucho daño."],
	"gym6": ["Selene usa ánimas de MENTE que prevén tus ataques.", "La Sombra y los Bichos la incomodan."],
}

const REGALOS := {
	"gift_berries": ["¡Hola! Recogí demasiadas bayas esta mañana. ¡Toma unas cuantas!", [["baya", 5]], "Las bayas crecen en los árboles de la región. ¡Y además curan!"],
	"gift_candy": ["¡He encontrado esto en la montaña! A mí no me sirve. ¡Para ti!", [["caramelo", 1], ["cinta_veloz", 1]], "¡Los caramelos raros son deliciosos! Bueno, eso dicen las ánimas."],
	"gift_ultra": ["¡Ahoy! Un viejo lobo de mar como yo ya no necesita esto. ¡Úsalo bien, joven entrenador!", [["superesfera", 5], ["baya_auto", 1]], "La Baya Auto cura a tu ánima automáticamente cuando está en apuros. ¡Una vez por combate!"],
	"gift_forge": ["¡Bienvenido a mi forja! Toma, un recuerdo de Brasa.", [["garra_afilada", 1], ["mineral", 5]], "¡Cuida ese amuleto! Lo forjé con lava del volcán."],
	"gift_wind": ["¡He encontrado esto volando por el pueblo! ¡Para ti!", [["esfera_rapida", 3]], "¡Corre como el viento!"],
}

static func guion(j, g: Dictionary, a: Actor) -> bool:
	var ui = j.m.ui
	var quien: String = g.get("nombre", "")
	var s: String = g.guion
	if s.begins_with("leader"):
		return await lider(j, int(s.substr(6)) - 1, g, a)
	if REGALOS.has(s):
		var r: Array = REGALOS[s]
		if j.flags.get(s, false):
			await ui.say(quien, r[2])
			return true
		j.flags[s] = true
		await ui.say(quien, r[0])
		var partes: Array = []
		for it in r[1]:
			if Jugar.nombre_objeto(it[0]) == it[0]:
				continue   # objeto que no existe en los datos
			j.dar(it[0], it[1])
			partes.append("%s%s" % [("%d × " % it[1]) if it[1] > 1 else "", Jugar.nombre_objeto(it[0])])
		j.m.sfx("aparece", -6.0)
		await ui.say("", "¡Recibiste %s!" % " y ".join(partes))
		j.guardar()
		return true
	match s:
		"shop":
			var tienda: String = g.get("js", {}).get("shop", "musgo")
			await ui.say(quien if quien != "" else "Dependienta", "¡Bienvenido! ¿Qué necesitas?")
			await ui.close_dialog()
			await abrir_menu(j, "tienda", _js_shops().get(tienda, []))
		"nurse":
			await ui.say("Enfermera", "¡Hola! Bienvenido al Centro Ánima. Aquí curamos a tus ánimas para que recuperen todas sus fuerzas.")
			j.curar_equipo()
			j.flags["ultima_cura"] = j.mapa
			await ui.say("Enfermera", "Gracias por esperar. ¡Tus ánimas están en plena forma! ¡Esperamos volver a verte!")
		"mom":
			if not j.flags.get("mom_talk", false):
				j.flags["mom_talk"] = true
				await ui.say("Mamá", "¡Buenos días! La Profesora Ceiba pasó por aquí. ¡Quiere verte en su laboratorio! Está al sur del pueblo.")
			else:
				await ui.say("Mamá", "¡Pareces cansado! Descansa un poco.")
				j.curar_equipo()
				j.flags["ultima_cura"] = j.mapa
				await ui.say("Mamá", "¡Tus ánimas están como nuevas! ¡Ánimo en tu viaje!")
		"guide":
			for l in CONSEJOS.get(j.mapa, ["¡Ánimo!"]):
				await ui.say("Guía", l)
			j.curar_equipo()
			await ui.say("Guía", "Te curé a tus ánimas. ¡A por la medalla!")
		"sage":
			await ui.say("Maestra", "Cada ánima tiene su Constelación: gana puntos al subir de nivel y los inviertes en nodos.")
			await ui.say("Maestra", "Ímpetu para el combate cercano, Temple para la distancia y Vigor para resistir.")
		"sister":
			if not j.flags.get("sister_gift", false):
				j.flags["sister_gift"] = true
				await ui.say("Lía", "¡Hola! Mi hermano ya se ha ido de viaje. Toma esto. ¡Te será útil!")
				j.dar("pocion", 3)
				j.dar("esfera", 2)
				await ui.say("", "¡Recibiste 3 Pociones y 2 Esferas!")
			else:
				await ui.say("Lía", "Si tus ánimas están heridas, ¡usa una Poción desde la mochila!")
		"prof":
			return await prof(j)
		"alba_block":
			await alba_block(j)
		"altar_quimeras":
			if not j.flags.get("altar_intro", false):
				j.flags["altar_intro"] = true
				for t in ["Bienvenido al Altar de Quimeras. Soy Ilse, su guardiana.", "Aquí, dos ánimas que confían plenamente en ti pueden fundirse en una criatura nueva.",
						"Solo ciertas parejas son compatibles, y cada fusión necesita un catalizador.", "Los alfas a veces los sueltan, y los jefes de las grietas siempre guardan alguno.",
						"Cuando consigas uno, su receta se revelará aquí."]:
					await ui.say("Ilse", t)
			await ui.close_dialog()
			await abrir_menu(j, "altar", [])
		"taller":
			if not j.flags.get("taller_intro", false):
				j.flags["taller_intro"] = true
				await ui.say("Artesana", "¡Bienvenido al Taller! Con bayas, minerales y hongos que recojas por las rutas puedo fabricarte esferas y medicinas.")
				await ui.say("Artesana", "Busca arbustos de bayas, vetas brillantes y corros de hongos. ¡Vuelven a crecer cada día!")
			await ui.close_dialog()
			await abrir_menu(j, "taller", [])
		"training":
			await ui.say(quien, "Este es el Campo de Práctica: aquí puedes entrenar sin perder nada.")
		"nyx":
			return await nyx(j, a)
		"dng_boss":
			return await jefe_grieta(j, g, a)
		"legend":
			var cr = g.get("criatura", "")
			var sp: String = cr[0] if cr is Array else String(cr)
			var nv: int = int(cr[1]) if cr is Array else 35
			if sp == "" or j.flags.get("leg_" + sp, false):
				return true
			j.m.shake = 8.0
			await ui.say("", "¡%s! El aire tiembla. El legendario %s te observa..." % [Jugar.ANIMA.get(sp, [sp])[0].to_upper(), Jugar.ANIMA.get(sp, [sp])[0]])
			await ui.close_dialog()
			j._g_rival = {}
			j._salvaje_ahora = true
			j._legendario = sp
			a.faded = true
			a.visible = false
			await j.combate(sp, nv, j._centro_combate(), null)
			return false
		_:
			await ui.say(quien, dice(g))
	return true

## reto de un líder de gimnasio
static func lider(j, i: int, g: Dictionary, a: Actor) -> bool:
	var d: Array = LIDERES[i]
	var f := "badge%d" % (i + 1)
	var quien := "Líder " + String(d[0])
	if j.flags.get(f, false):
		await j.m.ui.say(quien, d[5])
		return true
	var medalla: String = Jugar._js("badges")[i].name
	var e := {"titulo": quien, "equipo": d[1], "flag": f, "intro": d[2], "pierde": " ".join(d[3]),
		"despues": d[5], "premio": 100 * int(d[1][-1][1]), "lider": true, "medalla": medalla, "regalo": d[4]}
	var g2 := g.duplicate()
	g2.entrenador = e
	g2.nombre = quien
	await j._pelea_entrenador(g2, a)
	return false

static func pc(j) -> void:
	await j.m.ui.say("", "Encendiste la PC. Aquí guardas las ánimas que no caben en tu equipo.")
	await j.m.ui.close_dialog()
	await abrir_menu(j, "pc", [])

static func _js_shops() -> Dictionary:
	return Jugar._js("shops")

## abre la tienda o la PC (pantallas del menú) y espera a que se cierre
static func abrir_menu(j, que: String, lista: Array) -> void:
	j._set_estado("menu")
	var mn := Menu.new()
	j.ctl.get_parent().add_child(mn)
	if que == "tienda":
		mn.abrir_tienda(j, lista)
	elif que == "taller":
		mn.abrir_taller(j)
	elif que == "altar":
		mn.abrir_altar(j)
	else:
		mn.abrir_pc(j)
	await mn.cerrado
	j.guardar()
	j._set_estado("dialogo")

static func obstaculo(j, c: Dictionary) -> void:
	var que := {"U": ["Un arbusto espinoso bloquea el paso.", "cortar", "Cortar"], "V": ["Una roca agrietada bloquea el paso.", "romper", "Romper"],
		"¥": ["Un árbol caído bloquea el camino.", "", ""]}
	var q: Array = que.get(c.ch, ["Algo bloquea el paso.", "", ""])
	if q[1] == "":
		await j.m.ui.say("", q[0] + " Quizá alguien lo mueva más adelante.")
		return
	if not j.puede_campo(q[1]):
		await j.m.ui.say("", q[0] + " Un ánima con %s podría quitarlo." % q[2])
		return
	await j.m.ui.say("", "%s ¡Tu ánima usa %s!" % [q[0], q[2]])
	j.quitar(c.tile)

## Grietas Ánima (js/dungeon.js): cada una pide una medalla o haber terminado el capítulo 1
const GRIETA_PIDE := {"bosque": "badge1", "ruta3": "badge2", "ruta5": "chapter1_done"}
static func grieta(j) -> void:
	var ui = j.m.ui
	var R := {}
	for r in Jugar._js("rifts"):
		if r.map == j.mapa:
			R = r
	if R.is_empty():
		await ui.say("", "Una grieta brillante flota en el aire... pero está apagada.")
		return
	if not j.flags.get(GRIETA_PIDE.get(j.mapa, "badge1"), false):
		await ui.say("", "Una grieta brillante flota en el aire...")
		await ui.say("", R.needText)
		return
	var vivas := false
	for e in j.equipo:
		if int(e.hp) != 0:
			vivas = true
	if not vivas or not j.flags.get("got_starter", false):
		await ui.say("", "Tus ánimas no están en condiciones de entrar.")
		return
	var T: Dictionary = Grieta.TEMAS[R.theme]
	await ui.say("", "Una %s late con energía extraña..." % T.name)
	await ui.say("", "Dicen que cada vez que entras su interior es distinto, y que en el fondo duerme un alfa colosal.")
	var r: int = await ui.preguntar("", "No hay Centros Ánima dentro. ¿Entrar en la grieta?", ["Entrar", "No"])
	if r != 0:
		return
	await ui.close_dialog()
	await j.entrar_grieta(R.theme)

## el alfa colosal del fondo de la grieta
static func jefe_grieta(j, g: Dictionary, a: Actor) -> bool:
	var ui = j.m.ui
	var cr: Array = g.criatura
	j.m.shake = 10.0
	j.m.play_music("combate")
	await ui.say("", "¡Un %s ALFA colosal custodia el fondo de la grieta!" % Jugar.ANIMA.get(cr[0], [cr[0]])[0])
	await ui.say("", "Su aura roja hace temblar el suelo...")
	await ui.close_dialog()
	j._g_rival = {}
	j._salvaje_ahora = true
	j._jefe_grieta = g
	a.faded = true
	a.visible = false
	await j.combate(cr[0], int(cr[1]), j._centro_abierto(Vector2(g.x, g.y)), null)
	return false

## venciste (o atrapaste) al alfa colosal: botín, Piedra Retorno y un portal de salida
static func jefe_vencido(j, g: Dictionary) -> void:
	var ui = j.m.ui
	j.flags[g.oculto_si] = true
	j._set_estado("dialogo")
	var botin := Grieta.tesoro()
	j.m.sfx("aparece", -4.0)
	await ui.say("", "¡El alfa ha dejado un botín extraordinario!")
	var partes: Array = []
	for it in botin:
		if Jugar.nombre_objeto(it[0]) == it[0]:
			continue
		j.dar(it[0], int(it[1]))
		partes.append("%s ×%d" % [Jugar.nombre_objeto(it[0]), int(it[1])])
	await ui.say("", "Recibes: %s." % ", ".join(partes))
	j.stats["grietas"] = int(j.stats.get("grietas", 0)) + 1
	var cat: String = Quimeras.FUSIONES[j.rng.randi() % Quimeras.FUSIONES.size()].item
	j.dar(cat, 1)
	await ui.say("", "¡Entre el botín hay un catalizador: %s! (Altar de Quimeras, Ciudad Roca)" % Jugar.nombre_objeto(cat))
	if int(j.mochila.get("piedra_retorno", 0)) == 0:
		j.dar("piedra_retorno", 1)
		await ui.say("", "¡También encuentras una Piedra Retorno! Con ella podrás salir de cualquier grieta cuando quieras.")
	# portal de salida donde estaba el jefe
	j.m.L.disparadores.append({"x": int(floor(g.x)), "y": int(floor(g.y)), "w": 1, "h": 1, "script": "dng_exit"})
	j.m.mundo._grieta(Vector3(g.x, 0, g.y - 0.2), Color(1.0, 0.85, 0.45, 0.95))
	await ui.say("", "Se ha abierto un portal de salida.")
	await ui.close_dialog()
	j.guardar()
	j._set_estado("mundo")


## lo que dice alguien sin guion: su texto, o lo que dice en su rutina del día
static func dice(g: Dictionary) -> String:
	if g.has("dice") and not g.dice.is_empty():
		return g.dice[0]
	for r in g.get("js", {}).get("routine", []):
		if r.has("say"):
			return r.say[0]
		for st in r.get("steps", []):
			if st.has("say"):
				return st.say[0]
	return "¡Hola! Qué buen día para pasear con tu ánima."

# ---------------------------------------------------------------- comienzo (laboratorio)
static func prof(j) -> bool:
	var ui = j.m.ui
	var sp := "Profesora Ceiba"
	if not j.flags.get("got_starter", false):
		j.flags["met_prof"] = true
		var nom: String = Jugar.ANIMA[j.inicial][0]
		await ui.say(sp, "¡Ah, por fin llegas! Tu vecino ya está aquí, impaciente como siempre.")
		j._armar_gente_de_nuevo()
		await ui.say(sp, "Te prometí un ánima para tu viaje. Esta esfera guarda a %s. ¡Cuídalo mucho!" % nom)
		j.flags["got_starter"] = true
		j.comp.visible = true
		j.comp.faded = false
		j.comp.at(j.P.position / Main.T + Vector2(0.9, 0.2))
		await j.m._release(j.comp)
		j.m.play_music("victoria")
		await ui.say("", "¡Recibiste a %s!" % nom)
		var rk: String = Jugar._js("rival_pick").get(j.inicial, "buppa")
		var rival: Actor = j.m.A.get("lab_rival")
		await ui.say("Rival", "¡Entonces yo me quedo con este! ¡%s! ¡Vamos a ver de qué son capaces nuestras ánimas!" % Jugar.ANIMA.get(rk, [rk])[0])
		j.flags["rival_inicial"] = rk
		var g := {"id": "lab_rival", "nombre": "Rival", "entrenador": {"titulo": "Tu rival", "equipo": [[rk, 5]], "flag": "rival1_left",
			"intro": ["¡Combatamos!"], "pierde": "¿Qué? ¡Imposible! Bah... Solo ha sido suerte. ¡Voy a ser el mejor entrenador de la región!",
			"despues": "¡Nos vemos en el camino!", "premio": 0, "al_final": "prof_codice"}}
		await ui.close_dialog()
		await j._pelea_entrenador(g, rival)
		return false
	if j.flags.get("chapter1_done", false) and not j.flags.get("prof_legend_talk", false):
		j.flags["prof_legend_talk"] = true
		await ui.say(sp, "¡Lo has hecho de maravilla! He detectado tres señales de energía enormes en la región.")
		await ui.say(sp, "Una en el Bosque Susurro, otra en la Ruta 3 y otra al final del muelle de Puerto Marea. Creo que son los guardianes legendarios.")
		return true
	if j.flags.get("prof_legend_talk", false) and not j.flags.get("prof_ch2_talk", false):
		j.flags["prof_ch2_talk"] = true
		await ui.say(sp, "¡Noticias! Han reabierto la Ruta 4, al sur de Puerto Marea. Más allá hay tres gimnasios más: Brasa, Céfiro y Aurora.")
		return true
	# recompensas por el Códice
	var n: int = j.codice()
	for r in [[5, "superesfera", 5], [10, "lente_foco", 1], [20, "piedra_sinergia", 1], [30, "ultraesfera", 5], [40, "maestra", 1], [55, "caramelo", 5]]:
		if n >= r[0] and not j.flags.get("dexrw_%d" % r[0], false):
			j.flags["dexrw_%d" % r[0]] = true
			await ui.say(sp, "¡Ya has capturado %d tipos de ánimas! Toma esto como recompensa por tu investigación." % n)
			j.dar(r[1], r[2])
			await ui.say("", "¡Recibiste %s%s!" % [("%d × " % r[2]) if r[2] > 1 else "", Jugar.nombre_objeto(r[1])])
			return true
	await ui.say(sp, "Tu Códice tiene %d ánimas capturadas. Recuerda: el estilo con el que luchas decide la forma final de muchas ánimas." % n)
	return true

## después del primer combate con el rival: el Códice y las esferas
static func prof_codice(j) -> void:
	var ui = j.m.ui
	j.curar_equipo()
	var rv: Actor = j.m.A.get("lab_rival")
	if rv:
		await rv.walk([rv.position / Main.T + Vector2(0, 4)], 80.0)
		rv.faded = true
		rv.visible = false
	await ui.say("Profesora Ceiba", "¡Qué combate tan emocionante! Toma: esto es el CÓDICE ÁNIMA. Registra las ánimas que captures.")
	j.flags["got_dex"] = true
	j.dar("esfera", 5)
	await ui.say("", "¡Recibiste el Códice Ánima y 5 Esferas!")
	await ui.say("Profesora Ceiba", "En combate, toca Atrapar para lanzar una esfera: es más fácil si el ánima salvaje tiene poca vida.")
	await ui.say("Profesora Ceiba", "Ve al norte, pasando la Ruta 1, hasta Villa Musgo. ¡Allí está el primer gimnasio!")

static func alba_block(j) -> void:
	var ui = j.m.ui
	var a: Actor = j.m.A.get("alba_block")
	if a:
		a.show_emote("!")
	await ui.say("Ayudante", "¡Eh, espera! ¡No puedes salir del pueblo sin un ánima! Las ánimas salvajes de la hierba alta son peligrosas.")
	await ui.say("Ayudante", "La Profesora Ceiba te espera en su laboratorio, al sur.")
	await ui.close_dialog()
	await j.P.walk([j.P.position / Main.T + Vector2(0, 1.2)], 90.0)

# ---------------------------------------------------------------- disparadores (pisar un lugar)
const RIVALES := {
	"rival2": [["¡Espera! Así que tú también tienes la Medalla Peña.", "¡Mis ánimas se han hecho mucho más fuertes desde el laboratorio! ¡Te lo demostraré!"],
		[["alondro", 16], ["voltin", 15], ["hongui", 15], ["$2", 18]], "¡Grr! ¡Otra vez! He oído que el Equipo Eclipse está en la Cueva Eco, al final de la Ruta 3."],
	"rival3": [["Te estaba esperando. Tres medallas... Igual que yo.", "Este es nuestro combate definitivo. ¡Sin excusas!"],
		[["alondro", 25], ["dinamo", 24], ["pedrusco", 24], ["setalon", 24], ["$3", 27]], "...He perdido. Eres increíble, de verdad. ¡La próxima vez ganaré yo!"],
	"rival4": [["¡Sabía que vendrías por aquí!", "Cada combate nos cambia. ¡Veamos cuánto!"],
		[["tormentor", 34], ["basaltor", 34], ["tesloria", 35], ["nimbo", 34], ["$3", 37]], "Has vuelto a ganar... Al otro lado del lago está la Gruta Umbral. Sin luz no verás nada. ¡Nos vemos en la torre!"],
}

static func disparador(j, t: Dictionary) -> void:
	var s: String = t.script
	var ui = j.m.ui
	j._set_estado("dialogo")
	j.ctl.dir = Vector2.ZERO
	j.P.play("reposo")
	if s == "dng_next":
		Config.grieta.piso = int(Config.grieta.piso) + 1
		await ui.say("", "Bajas al piso %d..." % int(Config.grieta.piso))
		await ui.close_dialog()
		await j.ir_piso("")
		return
	if s == "dng_exit":
		await ui.say("", "Atraviesas el portal y vuelves a la superficie.")
		await ui.close_dialog()
		await j.salir_grieta("")
		return
	if s == "alba_block":
		await alba_block(j)
	elif RIVALES.has(s):
		var r: Array = RIVALES[s]
		var eq: Array = []
		for e in r[1]:
			if String(e[0]).begins_with("$"):
				eq.append([forma_rival(j, int(String(e[0]).substr(1))), e[1]])
			else:
				eq.append(e)
		var p: Vector2 = j.P.position / Main.T
		var rv: Actor = j.m.actor("rival_temp", "gente", "rival", p + Vector2(-3.0, 0), "lado")
		j.m.sfx("reto", -5.0)
		rv.show_emote("!")
		await rv.walk([p + Vector2(-1.1, 0)], 80.0)
		j.P.face_to(rv.position)
		var g := {"id": "rival_temp", "nombre": "Rival", "entrenador": {"titulo": "Tu rival", "equipo": eq, "flag": s + "_done",
			"intro": r[0], "pierde": r[2], "despues": "¡Nos vemos!", "premio": 40 * int(eq[-1][1]),
			"al_final": "fin_capitulo1" if s == "rival3" else "rival_se_va"}}
		await j._pelea_entrenador(g, rv)
		return
	elif s == "vesper2":
		var v: Actor = j.m.A.get("gu_vesper")
		var g := {"id": "gu_vesper", "nombre": "Comandante Vesper", "entrenador": {"titulo": "Comandante Vesper",
			"equipo": [["lunavela", 36], ["vampirax", 36], ["oniria", 37], ["penumbro", 37]], "flag": "vesper2_done",
			"intro": ["Vaya, vaya. El niño de la Cueva Eco.", "Esta vez la oscuridad juega a mi favor. ¡El Gran Eclipse no se detendrá!"],
			"pierde": "...Otra vez. Nyx no será tan amable. ¡Vámonos!", "despues": "", "premio": 60 * 37, "al_final": "se_van"}}
		await j._pelea_entrenador(g, v)
		return
	await ui.close_dialog()
	j._set_estado("mundo")

## el inicial del rival, en la etapa que toca (2 o 3)
static func forma_rival(j, etapa: int) -> String:
	var k: String = j.flags.get("rival_inicial", "buppa")
	for i in etapa - 1:
		var e: Array = Jugar.EVO.get(k, [])
		if e.is_empty():
			break
		k = e[0] if e[0] != "" else e[2].a
	return k

static func nyx(j, a: Actor) -> bool:
	if j.flags.get("nyx_done", false):
		await j.m.ui.say("Nyx", "Quizá... la luz y la sombra deban convivir.")
		return true
	var g := {"id": "te_nyx", "nombre": "Nyx", "entrenador": {"titulo": "Nyx", "lider": false,
		"equipo": [["penumbro", 40], ["vampirax", 41], ["lunavela", 41], ["micelion", 41], ["eclipsor", 45]], "flag": "nyx_done",
		"intro": ["Así que tú eres el famoso entrenador.", "Soy Nyx. Con el Gran Eclipse, todas las ánimas serán iguales en la oscuridad.", "No te dejaré estropearlo. ¡Contempla el poder de Eclipsor!"],
		"pierde": "No... la oscuridad... se disipa...", "despues": "Quizá... la luz y la sombra deban convivir.", "premio": 60 * 45, "al_final": "fin_capitulo2"}}
	await j._pelea_entrenador(g, a)
	return false

## lo que pasa al terminar ciertos combates (campo «al_final» del entrenador)
static func al_final(j, que: String, g: Dictionary) -> void:
	var ui = j.m.ui
	match que:
		"prof_codice":
			await prof_codice(j)
		"rival_se_va", "se_van":
			var a: Actor = j.m.A.get(g.id)
			if a:
				await a.walk([a.position / Main.T + Vector2(-3, 0)], 80.0)
				a.faded = true
				a.visible = false
		"fin_capitulo1":
			j.flags["chapter1_done"] = true
			j.m.play_music("victoria")
			j.m.ui.show_big("¡FIN DEL CAPÍTULO 1!", Color("#ffe080"), 3.0)
			await ui.say("", "Has derrotado a tres líderes, frustrado los planes del Equipo Eclipse y superado a tu rival.")
			await ui.say("", "La Profesora Ceiba quiere hablar contigo en Pueblo Alba. ¡Y la Ruta 4, al sur del puerto, acaba de reabrir!")
		"fin_capitulo2":
			j.flags["chapter2_done"] = true
			j.m.play_music("victoria")
			j.m.ui.show_big("¡FIN DEL CAPÍTULO 2!", Color("#ffe080"), 3.0)
			await ui.say("", "La luz vuelve a bañar la torre. Los eclipses han terminado y la Región Alba respira tranquila.")
			await ui.say("", "Has conseguido seis medallas y detenido el Gran Eclipse. Más allá del norte espera la Liga Ánima... pero esa es otra historia.")
