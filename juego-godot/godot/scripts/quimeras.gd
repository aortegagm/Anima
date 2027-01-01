class_name Quimeras
## Altar de Quimeras de Ciudad Roca (js/chimeras.js): dos ánimas de líneas concretas, en 2.ª etapa o más,
## con nivel y vínculo altos, más un catalizador (y a veces una hora) se funden en una especie nueva.
## Los catalizadores los sueltan a veces los alfas y siempre los jefes de las grietas.

const VINCULO := 120
static var FUSIONES: Array = Jugar._js("fusions")
static var _esp := {}

static func esp(k: String) -> Dictionary:
	if _esp.is_empty():
		for s in Jugar._js("species_list"):
			_esp[s.key] = s
	return _esp.get(k, {})

## primera forma de la línea
static func raiz(k: String) -> String:
	var s := esp(k)
	for _i in 4:
		if s.is_empty() or s.get("prev") == null:
			break
		k = String(s.prev)
		s = esp(k)
	return k

static func etapa(k: String) -> int:
	return int(esp(k).get("stage", 1))

static func conocida(j, f: Dictionary) -> bool:
	return j.flags.get("fus_" + f.to, false) or int(j.mochila.get(f.item, 0)) > 0 or j.atrapada(f.to)

static func candidatas(j, linea: String) -> Array:
	j.guardar_lider()
	return j.equipo.filter(func(e): return raiz(e.k) == linea and etapa(e.k) >= 2 and not esp(e.k).get("chimera", false))

static func hora_ok(f: Dictionary) -> bool:
	if not f.has("time"):
		return true
	return Reloj.de_dia() if f.time == "day" else not Reloj.de_dia()

## requisitos de una receta: {lineas: [[ok, texto]], lista: bool, A: [], B: []}
static func revisar(j, f: Dictionary) -> Dictionary:
	var ca := candidatas(j, f.a)
	var cb := candidatas(j, f.b)
	var ok := func(l: Array) -> Array:
		return l.filter(func(e): return int(e.nivel) >= int(f.lv) and int(e.get("vinculo", 70)) >= VINCULO)
	var A: Array = ok.call(ca)
	var B: Array = ok.call(cb)
	var lineas := [
		[not ca.is_empty(), "Línea de %s en 2.ª etapa o más" % esp(f.a).name],
		[not cb.is_empty(), "Línea de %s en 2.ª etapa o más" % esp(f.b).name],
		[not A.is_empty() and not B.is_empty(), "Ambas a Nv %d+ y con vínculo alto" % int(f.lv)],
		[int(j.mochila.get(f.item, 0)) > 0, "Catalizador: %s" % Jugar.nombre_objeto(f.item)],
	]
	if f.has("time"):
		lineas.append([hora_ok(f), "Debe ser de noche" if f.time == "night" else "Debe ser de día"])
	var lista := true
	for l in lineas:
		lista = lista and l[0]
	return {"lineas": lineas, "lista": lista, "A": A, "B": B}

## hace la fusión con las primeras que cumplen; devuelve la nueva ánima (o {} si no se pudo)
static func fundir(j, f: Dictionary) -> Dictionary:
	var ck := revisar(j, f)
	if not ck.lista:
		return {}
	var a: Dictionary = ck.A[0]
	var b: Dictionary = {}
	for e in ck.B:
		if e != a:
			b = e
			break
	if b.is_empty():
		return {}
	var nv := maxi(int(f.lv), roundi((int(a.nivel) + int(b.nivel)) / 2.0))
	var nueva := {"k": f.to, "nivel": nv, "exp": 0, "hp": -1,
		"vinculo": roundi((int(a.get("vinculo", 70)) + int(b.get("vinculo", 70))) / 2.0)}
	var ia: int = j.equipo.find(a)
	j.equipo[ia] = nueva
	j.equipo.erase(b)
	j.mochila[f.item] = int(j.mochila[f.item]) - 1
	j.flags["fus_" + f.to] = true
	j.flags["atrapado_" + f.to] = true
	j.vistos[f.to] = true
	j.poner_primero_forzado()
	return nueva

## catalizador que suelta un alfa: de una receta de su línea si la hay
static func catalizador_de(k: String, rng: RandomNumberGenerator) -> String:
	var r := raiz(k)
	var pool := FUSIONES.filter(func(f): return f.a == r or f.b == r)
	if pool.is_empty():
		pool = FUSIONES
	return pool[rng.randi() % pool.size()].item
