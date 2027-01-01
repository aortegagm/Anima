class_name Partida
## Guardado de la partida en user://partida.json (en el navegador queda en el almacenamiento
## de la página, así que sobrevive a cerrar la pestaña). Se guarda solo: al cambiar de mapa,
## después de cada combate, al cerrar el menú y cada 20 segundos caminando.

const RUTA := "user://partida.json"
const VERSION := 1

## el recorrido de prueba usa su propio archivo: no toca tu partida
static func ruta() -> String:
	return "user://recorrido.json" if Config.recorrido else RUTA

static func existe() -> bool:
	return FileAccess.file_exists(ruta()) and not cargar().is_empty()

static func cargar() -> Dictionary:
	if not FileAccess.file_exists(ruta()):
		return {}
	var f := FileAccess.open(ruta(), FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY or int(d.get("version", 0)) != VERSION:
		return {}
	return d

static func escribir(d: Dictionary) -> bool:
	d["version"] = VERSION
	d["fecha"] = Time.get_datetime_string_from_system()
	var tmp := ruta() + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("partida: no se pudo guardar (%s)" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(d))
	f.close()
	# se escribe aparte y luego se reemplaza: si se corta a la mitad, la partida anterior sigue sana
	DirAccess.rename_absolute(tmp, ruta())
	return true

static func borrar() -> void:
	if FileAccess.file_exists(ruta()):
		DirAccess.remove_absolute(ruta())

## Una línea para el botón «Continuar»: ánima, nivel, lugar y medallas.
static func resumen() -> String:
	var d := cargar()
	if d.is_empty():
		return ""
	var eq: Array = d.get("equipo", [])
	if eq.is_empty():
		return ""
	var e: Dictionary = eq[0]
	var nombre: String = Jugar.ANIMA[e.k][0] if Jugar.ANIMA.has(e.k) else String(e.k)
	var lugar: String = Jugar.nombre_mapa(d.get("mapa", "villa_musgo"))
	var nm := 0
	for i in 6:
		if d.get("flags", {}).get("badge%d" % (i + 1), false) or (i == 0 and d.get("flags", {}).get("medalla_raiz", false)):
			nm += 1
	var med := ("  ·  %d medalla%s" % [nm, "" if nm == 1 else "s"]) if nm > 0 else ""
	return "%s Nv %d  ·  %s%s" % [nombre, int(e.nivel), lugar, med]
