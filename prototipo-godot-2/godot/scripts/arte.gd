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
	return out

static func json(path: String):
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text())
