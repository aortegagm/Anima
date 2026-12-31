class_name Arte
## Carga de imágenes sin pasar por el importador (los PNG salen de Blender).

static var _cache := {}

static func tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	elif FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img:
			t = ImageTexture.create_from_image(img)
	_cache[path] = t
	return t

static func frames(folder: String, key: String, action: String, view: String) -> Array:
	var out := []
	var i := 0
	while true:
		var t := tex("res://arte/%s/%s/%s_%s_%d.png" % [folder, key, action, view, i])
		if t == null:
			break
		out.append(t)
		i += 1
	if out.is_empty() and folder == "animas":
		out = tira(key, action, view)
	return out

## Las 79 ánimas que ya tienen dibujos de PixelLab en el juego (assets/animas) se usan tal cual:
## una tira por acción y vista (frente, lado = mirando al oeste, espalda). Aquí se corta en cuadros.
static func tira(key: String, action: String, view: String) -> Array:
	var act := action
	if action == "respirar" or action == "reposo" or action == "parpadeo":
		act = "reposo"
	var v := "lado" if view == "izq" or view == "lado" else view
	var t: Texture2D = tex("res://arte/tiras/%s/%s_%s.png" % [key, act, v])
	if t == null:
		return []
	var img := t.get_image()
	if img.is_compressed():
		img.decompress()
	var h := img.get_height()
	var n := img.get_width() / h
	var out := []
	for i in n:
		if (act == "caminar" or act == "correr") and n == 9 and i == 0:
			continue   # el cuadro 0 es la pose quieta
		var f := img.get_region(Rect2i(i * h, 0, h, h))
		if view == "lado":
			f.flip_x()   # PixelLab dibuja mirando al oeste («izq»); «lado» es su espejo
		out.append(ImageTexture.create_from_image(f))
		if action == "reposo" or action == "parpadeo":
			break
	return out

static func json(path: String):
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text())
