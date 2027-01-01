class_name Reloj
## Reloj del juego (como js/clock.js): minutos del día 0-1440 y número de día (el 1 es lunes).
## Un día completo dura DIA_MIN minutos reales. Se guarda con la partida.

const DIA_MIN := 24.0
static var t := 9.0 * 60.0
static var dia := 1

static func avanzar(dt: float) -> void:
	var h0 := int(t / 60.0)
	t += dt * 1440.0 / (DIA_MIN * 60.0)
	if t >= 1440.0:
		t -= 1440.0
		dia += 1
		tirar_clima()
	var h1 := int(t / 60.0)
	if h1 != h0 and h1 in [6, 14, 20]:   # el clima cambia al amanecer, a media tarde y al anochecer
		tirar_clima()

# ---------------------------------------------------------------- clima (js/clock.js)
static var clima := "despejado"
static var _azar := RandomNumberGenerator.new()

static func tirar_clima() -> void:
	var r := _azar.randf()
	clima = "despejado" if r < 0.62 else ("lluvia" if r < 0.82 else ("nublado" if r < 0.94 else "tormenta"))

## clima efectivo en un mapa: bajo techo siempre despejado; en el bosque lo nublado es niebla; en el volcán no llueve
static func clima_en(L: Dictionary) -> String:
	if L.get("interior", false) or L.get("cueva", false) or L.get("grieta", false):
		return "despejado"
	if L.get("id", "") == "bosque" and clima == "nublado":
		return "niebla"
	if L.get("volcan", false) and es_lluvia(clima):
		return "nublado"
	return clima

static func es_lluvia(w: String) -> bool:
	return w == "lluvia" or w == "tormenta"

static func icono(w: String) -> String:
	return {"despejado": "☼" if de_dia() else "☾", "lluvia": "☂", "nublado": "☁", "tormenta": "☂", "niebla": "≈"}.get(w, "☼")

## oscuridad de la noche (0 de día, 0,72 de noche) y tinte del amanecer y el atardecer, como en el juego de antes
static func luz() -> Dictionary:
	var h := hora()
	var NOCHE := 0.72
	var a := 0.0
	var tinte := Color(0, 0, 0, 0)
	if h >= 21.0 or h < 4.5:
		a = NOCHE
	elif h < 7.0:
		var k := (h - 4.5) / 2.5
		a = NOCHE * (1.0 - ease(k, -2.0))
		tinte = Color(0.63, 0.44, 0.82, 0.25 * sin(k * PI))
	elif h < 16.5:
		a = 0.0
	elif h < 19.0:
		var k := (h - 16.5) / 2.5
		a = 0.22 * k
		tinte = Color(1.0, 0.5, 0.25, 0.3 * sin(minf(1.0, k * 1.2) * PI * 0.8))
	else:
		var k := (h - 19.0) / 2.0
		a = 0.22 + (NOCHE - 0.22) * ease(k, -2.0)
		tinte = Color(1.0, 0.38, 0.25, 0.2 * (1.0 - k))
	return {"a": a, "tinte": tinte}

static func hora() -> float:
	return t / 60.0

static func de_dia() -> bool:
	var h := hora()
	return h >= 6.0 and h < 18.0

static func fase() -> String:
	var h := hora()
	if h >= 5.0 and h < 7.0:
		return "amanecer"
	if h >= 7.0 and h < 17.0:
		return "día"
	if h >= 17.0 and h < 20.0:
		return "atardecer"
	return "noche"

static func texto() -> String:
	var mi := int(t)
	return "%02d:%02d" % [mi / 60, mi % 60]

const DIAS := ["Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado", "Domingo"]
static func nombre_dia() -> String:
	return DIAS[(dia - 1) % 7]
