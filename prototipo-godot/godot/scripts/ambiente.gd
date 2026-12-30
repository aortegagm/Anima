class_name Ambiente
extends Node2D
## Vida del pueblo: sombras de nubes que cruzan el suelo y mariposas.

var size := Vector2(960, 480)
var t := 0.0
var flies: Array = []
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	z_index = -4
	rng.seed = 3
	for i in 7:
		flies.append({"c": Vector2(rng.randf_range(80, size.x - 80), rng.randf_range(60, size.y - 60)),
			"r": Vector2(rng.randf_range(20, 50), rng.randf_range(10, 24)), "s": rng.randf_range(0.3, 0.7),
			"ph": rng.randf() * TAU, "col": [Color("#f8f4f0"), Color("#f4d040"), Color("#f08ab0")][i % 3]})

func _process(dt: float) -> void:
	t += dt
	queue_redraw()

func _draw() -> void:
	# sombras de nubes (muy suaves, en bandas de píxeles)
	for k in 3:
		var cx := fmod(t * 9.0 + k * 420.0, size.x + 400.0) - 200.0
		var cy := 90.0 + k * 150.0
		for ring in 3:
			var rx := 90.0 - ring * 22.0
			var ry := 34.0 - ring * 8.0
			var pts := PackedVector2Array()
			for i in 20:
				var a := TAU * i / 20.0
				var wob := 1.0 + 0.12 * sin(a * 3.0 + k)
				pts.append(Vector2(cx + cos(a) * rx * wob, cy + sin(a) * ry * wob).round())
			draw_colored_polygon(pts, Color(0.05, 0.08, 0.2, 0.035))
	# mariposas (dibujadas encima de todo, pequeñas)
	for f in flies:
		var a: float = t * f.s + f.ph
		var p: Vector2 = f.c + Vector2(sin(a * 1.3) * f.r.x, sin(a * 2.1) * f.r.y) + Vector2(0, -18)
		var flap := int(t * 10.0 + f.ph * 3.0) % 2 == 0
		var c: Color = f.col
		p = p.round()
		draw_rect(Rect2(p, Vector2(1, 1)), Color("#3a2a2a"))
		if flap:
			draw_rect(Rect2(p + Vector2(-2, -1), Vector2(2, 2)), c)
			draw_rect(Rect2(p + Vector2(1, -1), Vector2(2, 2)), c)
		else:
			draw_rect(Rect2(p + Vector2(-1, -2), Vector2(1, 2)), c)
			draw_rect(Rect2(p + Vector2(1, -2), Vector2(1, 2)), c)
