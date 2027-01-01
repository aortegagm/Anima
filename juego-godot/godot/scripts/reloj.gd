class_name Reloj
## Reloj del juego (como js/clock.js): minutos del día 0-1440 y número de día (el 1 es lunes).
## Un día completo dura DIA_MIN minutos reales. Se guarda con la partida.

const DIA_MIN := 24.0
static var t := 9.0 * 60.0
static var dia := 1

static func avanzar(dt: float) -> void:
	t += dt * 1440.0 / (DIA_MIN * 60.0)
	if t >= 1440.0:
		t -= 1440.0
		dia += 1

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
