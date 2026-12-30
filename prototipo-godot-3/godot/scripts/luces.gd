class_name Luces
extends Node2D
## Luz del estilo HD-2D: halos cálidos (faroles, ventanas) y motas de luz que flotan.
## Se dibujan sumando luz (modo aditivo); el filtro de pantalla las hace brillar y desenfoca
## las que quedan lejos del foco.

var spots: Array = []     # {p, r, col, a}
var motes: Array = []
var size := Vector2(960, 480)
var t := 0.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	z_index = 40
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	rng.seed = 21
	for i in 70:
		motes.append({"p": Vector2(rng.randf() * size.x, rng.randf() * size.y), "v": Vector2(rng.randf_range(-3, 3), rng.randf_range(-7, -2)),
			"r": rng.randf_range(0.6, 1.8), "ph": rng.randf() * TAU, "a": rng.randf_range(0.12, 0.35)})

func spot(p: Vector2, r: float, col: Color, a := 0.3) -> void:
	spots.append({"p": p, "r": r, "col": col, "a": a})

func _process(dt: float) -> void:
	t += dt
	for m in motes:
		m.p += m.v * dt + Vector2(sin(t * 0.7 + m.ph) * 4.0 * dt, 0)
		if m.p.y < -10:
			m.p.y = size.y + 10
			m.p.x = rng.randf() * size.x
	queue_redraw()

func _draw() -> void:
	for s in spots:
		var fl := 1.0 + 0.06 * sin(t * 7.0 + s.p.x) + 0.04 * sin(t * 13.0 + s.p.y)
		for k in 6:
			var f := 1.0 - k / 6.0
			var c: Color = s.col
			c.a = s.a * 0.22 * (1.0 - f * 0.6)
			draw_circle(s.p, s.r * f * fl, c)
	for m in motes:
		var tw := 0.6 + 0.4 * sin(t * 2.0 + m.ph)
		draw_circle(m.p, m.r, Color(1.0, 0.92, 0.7, m.a * tw))
		draw_circle(m.p, m.r * 2.2, Color(1.0, 0.85, 0.6, m.a * tw * 0.25))
