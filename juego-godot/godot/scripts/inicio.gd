extends Control
## Pantalla de inicio de la versión web: el navegador solo deja sonar el audio después de un toque.
## El dibujo está en titulo.gd (con la letra y los paneles del juego); aquí, qué hace cada botón.

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var t := Titulo.new()
	t.resumen = Partida.resumen()
	t.calidad = Config.calidad
	t.acciones = {
		"continuar": func():
			var d := Partida.cargar()
			Config.continuar = true
			Config.mapa = d.get("mapa", "villa_musgo")
			Config.llegada = null
			_empezar("jugar"),
		"nueva": func(k: String):
			Config.inicial = k
			Config.continuar = false
			Config.mapa = "casa_jugador"   # como en el juego: empiezas en tu casa
			Config.llegada = null
			_empezar("jugar"),
		"galeria": func(): _empezar("galeria"),
		"desfile": func(): _empezar("desfile"),
		"recorrido": func():   # recorre solo todas las mecánicas y al final muestra los FPS de cada parte
			print("inicio: recorrido de prueba, calidad ", Config.calidad)
			Medidor.empezar_recorrido(get_tree()),
		"laboratorio": func():
			Config.laboratorio = true
			_empezar("video"),
		"calidad": func(q: String): Config.calidad = q,
	}
	add_child(t)
	t.set_deferred("size", Vector2(1920, 1080))

func _empezar(modo: String) -> void:
	print("inicio: modo ", modo, " calidad ", Config.calidad)
	Config.modo = modo
	Config.iniciado = true
	get_tree().change_scene_to_file("res://escenas/main.tscn")
