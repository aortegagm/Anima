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
	"gift_wind": ["El viento de la cima trae cosas curiosas. Toma, para tu viaje.", [["pluma_viento", 1]], "Sopla fuerte aquí arriba, ¿verdad?"],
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
			await ui.say("Profesora Ceiba", "¡Lo estás haciendo muy bien! Tu Códice tiene %d ánimas." % j.equipo.size())
			await ui.say("Profesora Ceiba", "Recuerda: el estilo con el que luchas decide la forma final de muchas ánimas.")
		"legend":
			var sp: String = g.get("criatura", "")
			if sp == "" or j.flags.get("leg_" + sp, false):
				return true
			await ui.say("", "¡%s! El aire tiembla. El legendario te observa..." % Jugar.ANIMA.get(sp, [sp])[0].to_upper())
			await ui.close_dialog()
			j._g_rival = {}
			await j.combate(sp, int(g.get("js", {}).get("lv", 35)), j._centro_combate(), null)
			return false
		_:
			if g.has("dice"):
				await ui.say(quien, g.dice[0])
			else:
				await ui.say(quien, "…")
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

static func grieta(j) -> void:
	await j.m.ui.say("", "Una Grieta Ánima brilla en el aire. Adentro hay ánimas alfa y tesoros… (las grietas llegan en el siguiente paso)")
