class_name Misiones
## Encargos de los vecinos (js/world2.js y js/quests.js). Los que tienen uno muestran «!» sobre la
## cabeza y «?» cuando lo cumpliste o les traes algo. También se toman en el tablón de los Centros.
## Hasta 3 a la vez. Estado en j.misiones: id -> "active" | "done".
## Tipos: prog (un contador), deliver (llevar objetos), carry (llevar un paquete a otra persona).

const LISTA := [
	{"id": "q_hierba", "town": "musgo", "giver": "vm_old", "badges": 0, "title": "Mala hierba", "text": "Derrota 5 ánimas salvajes en la Ruta 2.", "prog": ["stat", "win_ruta2", 5], "reward": {"money": 400, "items": {"baya_dulce": 3}}},
	{"id": "q_dex", "town": "musgo", "giver": "vm_kid", "badges": 0, "title": "Coleccionista", "text": "Registra 6 especies capturadas en el Códice.", "prog": ["caught", "", 6], "reward": {"items": {"superesfera": 3}}},
	{"id": "q_bayas", "town": "musgo", "giver": "vm_baker", "badges": 0, "title": "Bayas para el pan", "text": "Lleva 4 Bayas Vigor al panadero de la villa.", "deliver": {"baya": 4}, "reward": {"money": 600, "items": {"baya_dulce": 2}}},
	{"id": "q_mineral", "town": "roca", "giver": "cr_miner1", "badges": 1, "title": "Mineral para la mina", "text": "Lleva 5 Minerales al minero de Ciudad Roca.", "deliver": {"mineral": 5}, "reward": {"money": 800, "items": {"esfera_pesada": 3}}},
	{"id": "q_noche", "town": "roca", "giver": "cr_sci", "badges": 1, "title": "Criaturas nocturnas", "text": "Captura un Umbrín (sale de noche y en cuevas).", "prog": ["species", "umbrin", 1], "reward": {"items": {"esfera_nocturna": 3}}},
	{"id": "q_alfa", "town": "roca", "giver": "cr_hiker", "badges": 1, "title": "Cazador de alfas", "text": "Derrota o captura un ánima alfa (aura roja).", "prog": ["stat", "alpha_win", 1], "reward": {"money": 1000, "items": {"caramelo": 1}}},
	{"id": "q_agua", "town": "marea", "giver": "pm_old", "badges": 2, "title": "Amigos del mar", "text": "Captura 2 especies de tipo Agua.", "prog": ["type", "agua", 2], "reward": {"items": {"esfera_red": 3, "hiperpocion": 1}}},
	{"id": "q_sigilo", "town": "marea", "giver": "pm_girl", "badges": 2, "title": "Pasos de gato", "text": "Captura 3 ánimas por sorpresa en el mapa, sin luchar.", "prog": ["stat", "stealth_catch", 3], "reward": {"money": 800, "items": {"cinta_veloz": 1}}},
	{"id": "q_hongos", "town": "marea", "giver": "pm_vendor", "badges": 2, "title": "Sopa de hongos", "text": "Lleva 3 Hongos Secos al vendedor del puerto.", "deliver": {"hongo_seco": 3}, "reward": {"items": {"hiperpocion": 2}}},
	{"id": "q_semillas", "town": "alba", "giver": "alba_farmer", "badges": 0, "title": "Semillas para el pan", "text": "Lleva el Paquete de Semillas al panadero de Villa Musgo.",
		"carry": {"item": "paquete_semillas", "to": "vm_baker", "say": ["¿Semillas de Pueblo Alba? ¡Justo lo que necesitaba para el pan de cereales!", "¡Dale las gracias a la granjera de mi parte!"]},
		"offer": ["¡Hola! ¿Vas hacia Villa Musgo?", "El panadero me pidió semillas para su pan. ¿Se las llevarías?"], "reward": {"money": 500, "items": {"pocion": 3}}},
	{"id": "q_ruta1", "town": "alba", "giver": "alba_man", "badges": 0, "title": "Hierba alta", "text": "Derrota 3 ánimas salvajes en la Ruta 1.", "prog": ["stat", "win_ruta1", 3],
		"offer": ["Las ánimas salvajes de la Ruta 1 asustan a los que vienen al pueblo.", "¿Podrías derrotar a 3 para que se calmen un poco?"], "reward": {"money": 300, "items": {"esfera": 5}}},
	{"id": "q_coleccion", "town": "alba", "giver": "alba_girl", "badges": 0, "title": "Ánimas nuevas", "text": "Captura 3 especies distintas.", "prog": ["caught", "", 3],
		"offer": ["¡Quiero ver ánimas que no conozco!", "¿Capturarías 3 especies distintas y me las enseñas?"], "reward": {"money": 300, "items": {"superesfera": 3}}},
	{"id": "q_carta", "town": "musgo", "giver": "vm_mail", "badges": 1, "title": "Correo urgente", "text": "Lleva la Carta Sellada a la corredora de Ciudad Roca.",
		"carry": {"item": "carta_sellada", "to": "cr_jogger", "say": ["¿Una carta para mí? ¡Es de mi hermano, que vive en el puerto!", "Dile al cartero que muchas gracias."]},
		"offer": ["¡Ay, tengo demasiadas cartas hoy!", "Esta va para la corredora de Ciudad Roca. ¿Me harías el favor?"], "reward": {"money": 900, "items": {"superpocion": 2}}},
	{"id": "q_grieta", "town": "musgo", "giver": "vm_artist", "badges": 1, "title": "La Grieta Ánima", "text": "Explora una Grieta Ánima y derrota a su alfa colosal.", "prog": ["stat", "grietas", 1],
		"offer": ["Quiero pintar el interior de una Grieta Ánima, pero me da miedo entrar.", "¿Explorarías una y derrotarías a su alfa colosal?"], "reward": {"money": 1500, "items": {"llave_esencia": 2, "caramelo": 1}}},
]
const QUIEN := {"vm_old": "Anciana de la villa", "vm_kid": "Niño de la villa", "vm_baker": "Panadera", "cr_miner1": "Minero", "cr_sci": "Científica",
	"cr_hiker": "Montañero", "pm_old": "Anciano del puerto", "pm_girl": "Chica del puerto", "pm_vendor": "Vendedora", "alba_farmer": "Granjero de Pueblo Alba",
	"alba_man": "Anciano del estanque", "alba_girl": "Chica de Pueblo Alba", "vm_mail": "Cartero de la villa", "vm_artist": "Pintora de la villa"}
const REGALO_AMIGO := {"vm_old": "lente_foco", "cr_miner1": "escama_dura", "pm_vendor": "baya_auto"}
const PUEBLO_CENTRO := {"centro_musgo": "musgo", "centro_roca": "roca", "centro_marea": "marea"}

static func estado(j, q: Dictionary) -> String:
	return String(j.misiones.get(q.id, "new"))

static func activas(j) -> Array:
	return LISTA.filter(func(q): return estado(j, q) == "active")

static func _especies(j) -> Array:
	var out: Array = []
	for k in j.flags:
		if String(k).begins_with("atrapado_"):
			out.append(String(k).substr(9))
	return out

static func progreso(j, q: Dictionary) -> Array:
	var p: Array = q.prog
	match p[0]:
		"stat":
			return [int(j.stats.get(p[1], 0)), int(p[2])]
		"caught":
			return [_especies(j).size(), int(p[2])]
		"species":
			return [1 if j.flags.get("atrapado_" + p[1], false) else 0, int(p[2])]
		"type":
			var n := 0
			for k in _especies(j):
				if p[1] in Jugar.ANIMA.get(k, ["", []])[1]:
					n += 1
			return [n, int(p[2])]
	return [0, 1]

static func cumplida(j, q: Dictionary) -> bool:
	if q.has("carry"):
		return j.flags.get("qdel_" + q.id, false)
	if q.has("deliver"):
		for k in q.deliver:
			if int(j.mochila.get(k, 0)) < int(q.deliver[k]):
				return false
		return true
	var pr := progreso(j, q)
	return pr[0] >= pr[1]

static func texto_progreso(j, q: Dictionary) -> String:
	if q.has("carry"):
		return "Entregado" if j.flags.get("qdel_" + q.id, false) else "Pendiente"
	if q.has("deliver"):
		var partes: Array = []
		for k in q.deliver:
			partes.append("%s %d/%d" % [Jugar.nombre_objeto(k), mini(int(q.deliver[k]), int(j.mochila.get(k, 0))), int(q.deliver[k])])
		return ", ".join(partes)
	var pr := progreso(j, q)
	return "%d/%d" % [mini(pr[0], pr[1]), pr[1]]

static func puede_ofrecer(j, q: Dictionary) -> bool:
	return estado(j, q) == "new" and j.medallas() >= int(q.badges) and activas(j).size() < 3 and (q.town != "alba" or j.flags.get("got_starter", false))

## marca sobre la cabeza: "!" encargo nuevo (en persona), "?" cumplido o paquete para esta persona
static func marca(j, id: String) -> String:
	if not j.flags.get("got_starter", false):
		return ""
	for q in LISTA:
		if estado(j, q) != "active":
			continue
		if q.has("carry") and q.carry.to == id and int(j.mochila.get(q.carry.item, 0)) > 0 and not j.flags.get("qdel_" + q.id, false):
			return "?"
		if q.giver == id and cumplida(j, q):
			return "?"
	for q in LISTA:
		if q.giver == id and q.has("offer") and puede_ofrecer(j, q):
			return "!"
	return ""

## al hablar con alguien: entregar, cobrar, recordar u ofrecer. true si se encargó del diálogo.
static func hablar(j, g: Dictionary) -> bool:
	var ui = j.m.ui
	var id: String = g.id
	var quien: String = g.get("nombre", "")
	for q in LISTA:   # entregar un paquete
		if estado(j, q) == "active" and q.has("carry") and q.carry.to == id and int(j.mochila.get(q.carry.item, 0)) > 0 and not j.flags.get("qdel_" + q.id, false):
			for l in q.carry.say:
				await ui.say(quien, l)
			j.mochila[q.carry.item] = int(j.mochila[q.carry.item]) - 1
			j.flags["qdel_" + q.id] = true
			j.m.sfx("aparece", -6.0)
			await ui.say("", "Entregado. Vuelve con: %s." % QUIEN.get(q.giver, "quien te lo pidió"))
			return true
	for q in activas(j):   # cobrar o recordar
		if q.giver != id:
			continue
		if not cumplida(j, q):
			await ui.say(quien, "¿Qué tal va mi encargo, «%s»? %s (%s)" % [q.title, q.text, texto_progreso(j, q)])
			return true
		if q.has("deliver"):
			for k in q.deliver:
				j.mochila[k] = int(j.mochila[k]) - int(q.deliver[k])
		j.misiones[q.id] = "done"
		j.stats["amigo_" + id] = int(j.stats.get("amigo_" + id, 0)) + 1
		j.m.sfx("aparece", -4.0)
		await ui.say(quien, "¡Muchísimas gracias por completar «%s»! Toma, te lo has ganado." % q.title)
		var partes: Array = []
		if q.reward.has("money"):
			j.dinero += int(q.reward.money)
			partes.append("$%d" % int(q.reward.money))
		for k in q.reward.get("items", {}):
			j.dar(k, int(q.reward.items[k]))
			partes.append("%s ×%d" % [Jugar.nombre_objeto(k), int(q.reward.items[k])])
		await ui.say("", "Recibes: %s." % ", ".join(partes))
		if REGALO_AMIGO.has(id) and not j.flags.get("fgift_" + id, false):
			j.flags["fgift_" + id] = true
			await ui.say(quien, "Eres de fiar. Quiero que tengas esto, era muy especial para mí.")
			j.dar(REGALO_AMIGO[id], 1)
			await ui.say("", "¡Recibiste %s!" % Jugar.nombre_objeto(REGALO_AMIGO[id]))
		j.guardar()
		return true
	for q in LISTA:   # ofrecer uno en persona
		if q.giver != id or not q.has("offer") or not puede_ofrecer(j, q):
			continue
		for i in q.offer.size() - 1:
			await ui.say(quien, q.offer[i])
		var r: int = await ui.preguntar(quien, q.offer[-1], ["Acepto", "Ahora no"])
		if r != 0:
			await ui.say(quien, "Bueno, si cambias de idea, aquí estaré.")
			return true
		j.misiones[q.id] = "active"
		if q.has("carry"):
			j.dar(q.carry.item, 1)
			await ui.say("", "Recibes: %s." % Jugar.nombre_objeto(q.carry.item))
		await ui.say("", "Nueva misión: «%s». %s La puedes ver en el menú, en MISIONES." % [q.title, q.text])
		j.marcas()
		return true
	return false

## tablón de encargos de los Centros Ánima
static func tablon(j) -> void:
	var ui = j.m.ui
	var pueblo: String = PUEBLO_CENTRO.get(j.mapa, "")
	var lista := LISTA.filter(func(q): return q.town == pueblo and j.medallas() >= int(q.badges) and not q.has("offer"))
	if lista.is_empty():
		await ui.say("", "El tablón de encargos está vacío. Vuelve más adelante.")
		return
	var nuevas := lista.filter(func(q): return estado(j, q) == "new")
	if nuevas.is_empty():
		await ui.say("", "Ya tomaste todos los encargos de este tablón.")
		return
	var ops: Array = []
	for q in nuevas:
		ops.append(q.title)
	ops.append("Salir")
	var r: int = await ui.preguntar("Tablón", "Encargos del pueblo. ¿Cuál tomas?", ops)
	if r >= nuevas.size():
		return
	var q: Dictionary = nuevas[r]
	if activas(j).size() >= 3:
		await ui.say("", "Solo puedes llevar 3 encargos a la vez.")
		return
	j.misiones[q.id] = "active"
	j.m.sfx("blip", -6.0)
	await ui.say("", "Aceptado: «%s». %s Habla con %s al terminar." % [q.title, q.text, QUIEN.get(q.giver, "quien lo pidió")])
	j.marcas()
