class_name BitFont
## La misma letra en píxeles que usa Ánima hoy (js/core.js), pasada a Godot.

const CELL_H := 11
const OFF := 2
const SPACE := 4
static var atlas: Texture2D
static var glyphs := {}

static func _ensure() -> void:
	if atlas:
		return
	var data: Dictionary = Arte.json("res://ui/font.json")
	var keys := data.keys()
	var img := Image.create(keys.size() * 8, CELL_H, false, Image.FORMAT_RGBA8)
	var cx := 0
	for ch in keys:
		var g: Dictionary = data[ch]
		var rows: Array = g["rows"]
		var off: int = int(g["off"])
		var w := 0
		for y in rows.size():
			var r: String = rows[y]
			w = max(w, r.length())
			for x in r.length():
				if r[x] == "1" and y + off < CELL_H:
					img.set_pixel(cx + x, y + off, Color.WHITE)
		glyphs[ch] = Vector2i(cx, w)
		cx += 8
	atlas = ImageTexture.create_from_image(img)

static func adv(ch: String) -> int:
	if ch == " ":
		return SPACE
	if glyphs.has(ch):
		return glyphs[ch].y + 1
	return SPACE

static func width(s: String) -> int:
	_ensure()
	var w := 0
	for ch in s:
		w += adv(ch)
	return max(0, w - 1)

static func draw(ci: CanvasItem, s: String, pos: Vector2, color := Color("#282030"), shadow = null, outline = null, ostep := 1.0) -> void:
	_ensure()
	if outline != null:
		for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw(ci, s, pos + d * ostep, outline, null, null, ostep)
	if shadow != null:
		draw(ci, s, pos + Vector2(1, 1), shadow)
	var px := pos.x if ostep < 1.0 else float(roundi(pos.x))
	var y := (pos.y if ostep < 1.0 else float(roundi(pos.y))) - OFF
	for ch in s:
		if glyphs.has(ch):
			var g: Vector2i = glyphs[ch]
			ci.draw_texture_rect_region(atlas, Rect2(px, y, g.y, CELL_H), Rect2(g.x, 0, g.y, CELL_H), color)
		px += adv(ch)
