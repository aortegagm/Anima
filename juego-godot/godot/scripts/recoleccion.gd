class_name Recoleccion
## Recolección (js/world2.js): arbustos de bayas, vetas de mineral y corros de hongos en las rutas.
## Se recogen una vez por día del juego y vuelven a crecer al día siguiente.
## El Taller (Artesana de los Centros) fabrica esferas y medicinas con lo recogido.

const NOMBRE := {"baya": "del arbusto de bayas", "mineral": "de la veta de mineral", "hongo": "del corro de hongos"}
static var RECETAS: Array = Jugar._js("recipes")

static func nodos(mapa: String) -> Array:
	return Jugar._js("nodes").get(mapa, [])

static func clave(mapa: String, n: Array) -> String:
	return "%s:%d:%d" % [mapa, int(n[0]), int(n[1])]

static func ahora() -> int:
	return Reloj.dia * 1440 + int(Reloj.t)

static func listo(j, n: Array) -> bool:
	return int(j.nodos_rec.get(clave(j.mapa, n), 0)) <= ahora()

static func dar_de(k: String, rng: RandomNumberGenerator) -> Array:
	match k:
		"baya":
			return [["baya_dulce", 1], ["baya", 1]] if rng.randf() < 0.35 else [["baya", rng.randi_range(1, 2)]]
		"mineral":
			return [["mineral", rng.randi_range(1, 2)]]
	return [["hongo_seco", rng.randi_range(1, 2)]]

static func recoger(j, n: Array) -> void:
	var ui = j.m.ui
	var nom: String = NOMBRE.get(n[2], "arbusto")
	if not listo(j, n):
		await ui.say("", "Un %s. Ya lo recogiste; volverá a crecer mañana." % nom)
		return
	var got := dar_de(n[2], j.rng)
	j.nodos_rec[clave(j.mapa, n)] = ahora() + 1440
	var partes: Array = []
	for it in got:
		j.dar(it[0], int(it[1]))
		partes.append("%s ×%d" % [Jugar.nombre_objeto(it[0]), int(it[1])])
	j.m.sfx("aparece", -8.0)
	j.m.mundo.nodo_recogido(int(n[0]), int(n[1]))
	await ui.say("", "Recoges %s: %s." % [nom, ", ".join(partes)])
	j.guardar()

static func puede_hacer(j, r: Dictionary) -> bool:
	for k in r.need:
		if int(j.mochila.get(k, 0)) < int(r.need[k]):
			return false
	return true

static func fabricar(j, r: Dictionary) -> bool:
	if not puede_hacer(j, r):
		return false
	for k in r.need:
		j.mochila[k] = int(j.mochila[k]) - int(r.need[k])
	j.dar(r.out, int(r.qty))
	j.stats["crafted"] = int(j.stats.get("crafted", 0)) + 1
	return true
