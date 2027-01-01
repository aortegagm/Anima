class_name Botin
## Equipamiento del entrenador (js/gear.js): 6 ranuras (Brazalete, Anillo, Colgante, Botas, Emblema,
## Talismán) que ayudan a todas tus ánimas; 6 rarezas; lo sueltan los salvajes (poco), los alfas y los
## jefes (mucho y mejor). Lo que sobra se desmonta en Fragmentos.
## Una pieza: {id, slot, rar, lv, base: {k, v}, aff: [{k, v, t?}], f, m, uniq?}

const MAX_BOLSA := 60
static var RAREZA: Array = Jugar._js("rarity")
static var RANURAS: Array = Jugar._js("gear_slots")
static var STATS: Dictionary = Jugar._js("gear_stats")
static var UNICOS: Dictionary = Jugar._js("gear_unique")
static var FORMAS: Dictionary = Jugar._js("gear_forms")
static var MATS: Array = Jugar._js("gear_mats")
static var ADJ: Dictionary = Jugar._js("gear_adj")
const GENERO := {"m": 0, "f": 1, "mp": 2, "fp": 3}
const TIPOS := ["normal", "fuego", "agua", "planta", "electrico", "roca", "viento", "bicho", "sombra", "mente"]
const NOMBRE_TIPO := {"normal": "Normal", "fuego": "Fuego", "agua": "Agua", "planta": "Planta", "electrico": "Eléctrico",
	"roca": "Roca", "viento": "Viento", "bicho": "Bicho", "sombra": "Sombra", "mente": "Mente"}

static var rng := RandomNumberGenerator.new()

# ---------------------------------------------------------------- generación
static func rareza(suerte := 0.0, minimo := 0) -> int:
	var w: Array = []
	var base := [620.0, 250.0, 95.0, 28.0, 6.5, 0.0]
	for i in 6:
		w.append(base[i] * pow(1.0 + suerte, i * 0.75))
	w[5] = 0.35 * pow(suerte, 1.5) if suerte >= 1.0 else 0.0
	for i in minimo:
		w[i] = 0.0
	var tot := 0.0
	for x in w:
		tot += x
	var r := rng.randf() * tot
	for i in 6:
		r -= w[i]
		if r <= 0.0:
			return i
	return maxi(minimo, 0)

static func valor(k: String, rar: int, lv: int, f := 1.0) -> int:
	return maxi(1, int(round(float(STATS[k].v) * float(RAREZA[rar].mul) * (1.0 + lv / 50.0) * f)))

static func hacer(slot: String, rar: int, lv: int, id: int) -> Dictionary:
	var sl: Dictionary = {}
	for s in RANURAS:
		if s.k == slot:
			sl = s
	var bk: String = sl.base if sl.get("base") != null else ["crit", "cd", "syn"][rng.randi() % 3]
	var it := {"id": id, "slot": slot, "rar": rar, "lv": lv, "base": {"k": bk, "v": valor(bk, rar, lv)}, "aff": [],
		"f": rng.randi() % FORMAS[slot].size(), "m": rng.randi() % MATS[rar].size()}
	var usados := [bk]
	for i in int(RAREZA[rar].affixes):
		var llaves: Array = []
		for k in STATS:
			if not k in usados:
				llaves.append(k)
		var k: String = llaves[rng.randi() % llaves.size()]
		var a := {"k": k, "v": valor(k, rar, lv, rng.randf_range(0.5, 0.75))}
		if k == "tipo":
			a.t = TIPOS[rng.randi() % TIPOS.size()]
		else:
			usados.append(k)
		it.aff.append(a)
	if rar >= 4:
		var u: Array = UNICOS[str(rar)]
		it.uniq = u[rng.randi() % u.size()].k
	return it

## vuelve a sortear los efectos extra de una pieza (reforjar)
static func reforjar(it: Dictionary) -> void:
	var nueva := hacer(it.slot, int(it.rar), int(it.lv), int(it.id))
	it.aff = nueva.aff

static func al_azar(lv: int, suerte: float, minimo: int, id: int) -> Dictionary:
	return hacer(RANURAS[rng.randi() % RANURAS.size()].k, rareza(suerte, minimo), lv, id)

# ---------------------------------------------------------------- nombres y textos
static func unico(it: Dictionary) -> Dictionary:
	if not it.has("uniq"):
		return {}
	for u in UNICOS.get(str(int(it.rar)), []):
		if u.k == it.uniq:
			return u
	return {}

static func nombre(it: Dictionary) -> String:
	var fs: Array = FORMAS[it.slot]
	var fo: Array = fs[int(it.f) % fs.size()]
	var u := unico(it)
	if not u.is_empty():
		return "%s %s" % [fo[0], u.name]
	var mejor := {}
	for a in it.aff:
		if mejor.is_empty() or a.v > mejor.v:
			mejor = a
	var adj := ""
	if not mejor.is_empty():
		var ak: String = mejor.t if mejor.k == "tipo" else mejor.k
		if ADJ.has(ak):
			adj = ADJ[ak][GENERO[fo[1]]]
	var ms: Array = MATS[int(it.rar)]
	var mat: String = ms[int(it.m) % ms.size()][0]
	var partes := [fo[0]]
	if adj != "":
		partes.append(adj)
	if mat != "":
		partes.append(mat)
	return " ".join(partes)

static func texto(a: Dictionary) -> String:
	var s: Dictionary = STATS[a.k]
	var etq: String = ("Daño " + NOMBRE_TIPO.get(a.get("t", ""), "")) if a.k == "tipo" else s.name
	return "%s %s%d%%" % [etq, "−" if s.get("neg", false) else "+", int(a.v)]

static func color(it: Dictionary) -> Color:
	return Color(RAREZA[int(it.rar)].color)

static func puntaje(it) -> int:
	if it == null or (it is Dictionary and it.is_empty()):
		return 0
	var s := int(it.base.v)
	for a in it.aff:
		s += int(a.v)
	return s + (25 if it.has("uniq") else 0)

# ---------------------------------------------------------------- totales (lo que suma todo lo equipado)
static func totales(eq: Dictionary) -> Dictionary:
	var t := {"uniq": {}, "tipo": {}}
	for k in eq:
		var it: Dictionary = eq[k]
		for a in [it.base] + Array(it.aff):
			if a.k == "tipo":
				t.tipo[a.t] = int(t.tipo.get(a.t, 0)) + int(a.v)
			else:
				t[a.k] = int(t.get(a.k, 0)) + int(a.v)
		if it.has("uniq"):
			t.uniq[it.uniq] = true
	for k in STATS:
		if k != "tipo" and t.has(k):
			t[k] = mini(int(t[k]), int(STATS[k].cap))
	for k in t.tipo:
		t.tipo[k] = mini(int(t.tipo[k]), int(STATS.tipo.cap))
	return t

## ¿suelta algo este rival? (salvaje, alfa, jefe de grieta, legendario, entrenador)
static func soltar(lv: int, salvaje: bool, alfa: bool, jefe: bool, legendario: bool, en_grieta: bool, t: Dictionary, id: int) -> Dictionary:
	var prob := 0.06
	var suerte := 0.0
	var minimo := 0
	if salvaje:
		if en_grieta:
			prob = 0.15
			suerte = 0.6
		if alfa:
			prob = 0.65
			suerte = 1.6 if en_grieta else 1.2
		if jefe:
			prob = 1.0
			suerte = 2.5
			minimo = 2
		if legendario:
			prob = 1.0
			suerte = 2.5
			minimo = 3
	else:
		prob = 0.08
		suerte = 0.3
		if jefe:
			prob = 1.0
			suerte = 1.4
			minimo = 1
	if t.get("uniq", {}).has("avaricia"):
		prob *= 2.0
		suerte += 0.8
	suerte *= 1.0 + float(t.get("botin", 0)) / 100.0
	if rng.randf() >= prob:
		return {}
	return al_azar(lv, suerte, minimo, id)
