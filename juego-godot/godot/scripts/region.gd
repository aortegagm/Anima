class_name Region
## Mapa de la región (js/ux.js + chapter2.js): lugares, caminos y viaje en Carruaje Ánima
## entre pueblos ya visitados (desde la primera medalla, solo al aire libre).

static var D: Dictionary = Jugar._js("region")

## lugar de la región al que pertenece un mapa (un interior cuenta como su pueblo)
static func de(id: String) -> String:
	for _i in 4:
		if id == "" or id == "dng":
			return ""
		if D.nodes.has(id):
			return id
		var L: Dictionary = Arte.json("res://datos/mapas/%s.json" % id)
		var p = L.get("padre")
		if p == null or String(p) == "":
			return ""
		id = String(p)
	return ""

static func visible(j, id: String) -> bool:
	var nd: Dictionary = D.nodes[id]
	return not nd.has("ch") or j.flags.get("chapter1_done", false)

static func pueblos(j) -> Array:
	return D.nodes.keys().filter(func(k): return D.nodes[k].kind == "town" and visible(j, k))

## dónde aparecer al llegar: frente al Centro Ánima, o el inicio del mapa
static func llegada(id: String) -> Array:
	var L: Dictionary = Arte.json("res://datos/mapas/%s.json" % id)
	for s in L.get("salidas", []):
		if String(s.get("a", "")).begins_with("centro_") and s.has("tile"):
			return [s.tile[0] + 0.5, s.tile[1] + 1.7, "frente"]
	var ini = L.get("inicio")
	if ini is Array and ini.size() >= 2:
		return [ini[0] + 0.5, ini[1] + 0.5, "frente"]
	# sin Centro ni inicio: la casilla libre (y sin pasto alto) más cerca del centro del mapa
	var rows: Array = L.get("rows", [])
	var libres: String = L.get("libres", ".")
	var c := Vector2i(int(L.get("w", 30)) / 2, rows.size() / 2)
	for r in 30:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var x := c.x + dx
				var y := c.y + dy
				if y < 1 or y >= rows.size() - 1 or x < 1 or x >= String(rows[y]).length() - 1:
					continue
				var ch := String(rows[y])[x]
				if ch != "," and ch in libres and String(rows[y + 1])[x] in libres:
					return [x + 0.5, y + 0.6, "frente"]
	return [c.x + 0.5, c.y + 0.5, "frente"]

## intenta viajar: devuelve el texto de por qué no, o "" si se puede
static func por_que_no(j, id: String) -> String:
	if not j.visitados.has(id):
		return "Aún no has visitado este lugar."
	if id == de(j.mapa):
		return "Ya estás aquí."
	if j.medallas() < 1:
		return "El Carruaje Ánima se desbloquea al conseguir tu primera medalla."
	if j.m.L.get("interior", false) or j.m.L.get("cueva", false) or j.mapa == "dng":
		return "Solo puedes llamar al carruaje al aire libre."
	return ""
