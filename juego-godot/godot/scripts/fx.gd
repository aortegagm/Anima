class_name Fx
extends Node2D
## Efectos en píxeles: chispas, fuego, burbujas, chorro de agua, zarpazos, ondas,
## números de daño y la esfera de captura. Todo se dibuja a la resolución del juego
## (480 × 270), así que sale con la misma nitidez que el resto.

signal hit(kind)

var parts: Array = []     # {p, v, life, max, col, size, g, kind, drag}
var shots: Array = []     # proyectiles
var beams: Array = []
var rings: Array = []
var slashes: Array = []
var texts: Array = []
var ghosts: Array = []    # estela de la esquiva
var rng := RandomNumberGenerator.new()

const FIRE := [Color("#fff6b0"), Color("#ffd84a"), Color("#ff9a2a"), Color("#e8501e"), Color("#8a2a1a")]
const WATER := [Color("#ffffff"), Color("#c8ecff"), Color("#7cc4f4"), Color("#3a88d8")]

func _ready() -> void:
	rng.seed = 42
	z_index = 50

func p_add(p: Vector2, v: Vector2, life: float, col: Color, size := 1.0, g := 0.0, kind := "", drag := 0.0) -> void:
	parts.append({"p": p, "v": v, "life": life, "max": life, "col": col, "size": size, "g": g, "kind": kind, "drag": drag})

# ---------------------------------------------------------------- ráfagas
func burst_fire(p: Vector2, n := 18, power := 60.0) -> void:
	for i in n:
		var a := rng.randf() * TAU
		var s := rng.randf_range(0.3, 1.0) * power
		p_add(p, Vector2(cos(a), sin(a) * 0.6) * s + Vector2(0, -20), rng.randf_range(0.3, 0.7), FIRE[rng.randi() % 3], rng.randf_range(1, 3), -40, "fuego", 2.0)

func burst_sparks(p: Vector2, col := Color("#fff4c0"), n := 12) -> void:
	for i in n:
		var a := rng.randf() * TAU
		p_add(p, Vector2(cos(a), sin(a)) * rng.randf_range(50, 120), rng.randf_range(0.15, 0.35), col, rng.randf_range(1, 2), 0, "chispa", 6.0)

func burst_water(p: Vector2, n := 16) -> void:
	for i in n:
		var a := rng.randf_range(-PI, 0)
		p_add(p, Vector2(cos(a) * rng.randf_range(20, 70), sin(a) * rng.randf_range(40, 100)), rng.randf_range(0.4, 0.8), WATER[rng.randi() % 4], rng.randf_range(1, 2), 260, "gota")

func sparkle(p: Vector2, n := 10, col := Color("#ffffff"), r := 24.0) -> void:
	for i in n:
		var o := Vector2(rng.randf_range(-r, r), rng.randf_range(-r, r) * 0.7)
		p_add(p + o, Vector2(0, -12), rng.randf_range(0.4, 0.9), col, 1, 0, "estrella")

func ring(p: Vector2, col: Color, r0: float, r1: float, dur := 0.35, w := 2.0, squash := 0.45) -> void:
	rings.append({"p": p, "col": col, "r0": r0, "r1": r1, "t": 0.0, "dur": dur, "w": w, "sq": squash})

func slash(p: Vector2, right := true) -> void:
	slashes.append({"p": p, "t": 0.0, "dur": 0.28, "right": right})

func pop_text(p: Vector2, s: String, col: Color, big := false) -> void:
	# un aviso igual que aún se ve (p. ej. dos «Poco eficaz…» seguidos): se reinicia en vez de encimarse
	if not s.is_valid_int():
		for q in texts:
			if q.s == s and q.t < 0.7:
				q.t = 0.0
				q.p = p
				return
	# si justo ahí hay otro texto recién salido, este va un poco más arriba
	for vez in 3:
		var choca := false
		for q in texts:
			if q.t < 0.45 and absf(q.p.x - p.x) < 40.0 and absf(q.p.y - p.y) < 12.0:
				choca = true
				break
		if not choca:
			break
		p.y -= 13.0
	texts.append({"p": p, "s": s, "col": col, "t": 0.0, "dur": 1.0 if not big else 1.4, "big": big})

func aura(p: Vector2, dur := 1.2) -> void:
	shots.append({"kind": "aura", "p": p, "t": 0.0, "dur": dur})

## Copia fantasma de un actor (estela al esquivar).
func ghost(a: Node2D, tex: Texture2D, anchor: Vector2, sc: float, col := Color(0.55, 0.85, 1.0, 0.6)) -> void:
	if tex:
		ghosts.append({"p": a.position, "tex": tex, "an": anchor, "sc": sc, "t": 0.0, "dur": 0.3, "col": col})

# ---------------------------------------------------------------- proyectiles
func shoot(kind: String, from: Vector2, to: Vector2, dur: float, arc := 0.0) -> void:
	shots.append({"kind": kind, "a": from, "b": to, "t": 0.0, "dur": dur, "arc": arc, "p": from})
	await get_tree().create_timer(dur).timeout

func beam(from: Vector2, to: Vector2, dur: float) -> void:
	beams.append({"a": from, "b": to, "t": 0.0, "dur": dur})

# ---------------------------------------------------------------- bucle
func _process(dt: float) -> void:
	for q in parts:
		q.v.y += q.g * dt
		if q.drag > 0.0:
			q.v *= max(0.0, 1.0 - q.drag * dt)
		q.p += q.v * dt
		q.life -= dt
	parts = parts.filter(func(q): return q.life > 0.0)
	for s in shots:
		s.t += dt
		var k: float = clampf(s.t / s.dur, 0.0, 1.0)
		if s.has("a"):
			var p: Vector2 = s.a.lerp(s.b, k)
			p.y -= sin(k * PI) * s.arc
			s.p = p
		match s.kind:
			"ascua":
				for i in 3:
					p_add(s.p + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3)), Vector2(rng.randf_range(-15, 15), rng.randf_range(-30, -5)), rng.randf_range(0.2, 0.45), FIRE[rng.randi() % 4], rng.randf_range(1, 2.5), -30, "fuego", 1.0)
			"burbuja":
				if rng.randf() < 0.3:
					p_add(s.p, Vector2(0, -10), 0.3, WATER[1], 1, 0, "")
			"esfera":
				if rng.randf() < 0.5:
					p_add(s.p, Vector2.ZERO, 0.25, Color("#fff8d0"), 1, 0, "")
			"aura":
				for i in 2:
					var a := rng.randf() * TAU
					p_add(s.p + Vector2(cos(a) * 14, sin(a) * 6 + 2), Vector2(0, rng.randf_range(-50, -25)), rng.randf_range(0.3, 0.6), FIRE[rng.randi() % 4], rng.randf_range(1, 3), -20, "fuego")
		if s.t >= s.dur and not s.get("done", false):
			s.done = true
			if s.kind != "aura":
				hit.emit(s.kind)
	shots = shots.filter(func(s): return not s.get("done", false))
	for b in beams:
		b.t += dt
		if rng.randf() < 0.9:
			var k := rng.randf()
			var p: Vector2 = b.a.lerp(b.b, k)
			p_add(p + Vector2(0, rng.randf_range(-4, 4)), Vector2(rng.randf_range(-10, 10), rng.randf_range(-30, 10)), 0.35, WATER[rng.randi() % 3], 1, 120, "gota")
		if rng.randf() < 0.8:
			burst_water(b.b, 2)
	beams = beams.filter(func(b): return b.t < b.dur)
	for g in ghosts: g.t += dt
	ghosts = ghosts.filter(func(g): return g.t < g.dur)
	for r in rings: r.t += dt
	rings = rings.filter(func(r): return r.t < r.dur)
	for s in slashes: s.t += dt
	slashes = slashes.filter(func(s): return s.t < s.dur)
	for x in texts: x.t += dt
	texts = texts.filter(func(x): return x.t < x.dur)
	queue_redraw()

func _px(p: Vector2, s: float, c: Color) -> void:
	var n := maxf(1.0, roundf(s))
	draw_rect(Rect2((p - Vector2(n, n) * 0.5).round(), Vector2(n, n)), c)

func _circle(p: Vector2, r: float, c: Color) -> void:
	draw_circle(p.round(), r, c)

func _draw() -> void:
	for g in ghosts:
		var c: Color = g.col
		c.a *= 1.0 - g.t / g.dur
		draw_set_transform(g.p, 0.0, Vector2(g.sc, g.sc))
		draw_texture(g.tex, -g.an, c)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# ondas
	for r in rings:
		var k: float = r.t / r.dur
		var rad: float = lerpf(r.r0, r.r1, 1.0 - pow(1.0 - k, 2.0))
		var c: Color = r.col
		c.a *= 1.0 - k
		var pts := PackedVector2Array()
		for i in 25:
			var a := TAU * i / 24.0
			pts.append((r.p + Vector2(cos(a) * rad, sin(a) * rad * r.sq)).round())
		draw_polyline(pts, c, r.w)
	# chorro de agua
	for b in beams:
		var dir: Vector2 = (b.b - b.a)
		var n := dir.normalized().orthogonal()
		var grow: float = clampf(b.t / 0.12, 0.0, 1.0)
		var end: Vector2 = b.a + dir * grow
		var fade: float = clampf((b.dur - b.t) / 0.15, 0.0, 1.0)
		for layer in [[9.0, WATER[3]], [6.0, WATER[2]], [3.0, WATER[1]], [1.0, WATER[0]]]:
			var pts := PackedVector2Array()
			var steps := 18
			for i in steps + 1:
				var k := float(i) / steps
				var w: float = sin(k * 14.0 - b.t * 30.0) * 1.5
				pts.append((b.a.lerp(end, k) + n * w).round())
			draw_polyline(pts, layer[1], layer[0] * fade + 0.5)
		_circle(end, 9 * fade, WATER[2])
		_circle(end, 5 * fade, WATER[1])
	# partículas
	for q in parts:
		var k: float = q.life / q.max
		var c: Color = q.col
		match q.kind:
			"fuego":
				var idx := clampi(int((1.0 - k) * 4.0), 0, 4)
				c = FIRE[idx]
				_px(q.p, q.size * (0.5 + k), c)
			"estrella":
				c.a = k
				var s := 1.0 if k < 0.5 else 2.0
				draw_rect(Rect2(q.p.round() - Vector2(s, 0), Vector2(s * 2 + 1, 1)), c)
				draw_rect(Rect2(q.p.round() - Vector2(0, s), Vector2(1, s * 2 + 1)), c)
			_:
				c.a = minf(1.0, k * 2.0)
				_px(q.p, q.size, c)
	# proyectiles
	for s in shots:
		var p: Vector2 = s.p
		match s.kind:
			"ascua":
				var fl: float = 1.0 + sin(s.t * 40.0) * 0.6
				_circle(p, 10 + fl, Color(1.0, 0.4, 0.1, 0.3))
				_circle(p, 7, FIRE[3])
				_circle(p, 5.5, FIRE[2])
				_circle(p + Vector2(-1, -1), 3.5, FIRE[1])
				_circle(p + Vector2(-2, -2), 1.5, FIRE[0])
			"burbuja":
				var wob: float = sin(s.t * 18.0) * 0.8
				var r := 7.0 + wob
				_circle(p, r, Color(0.55, 0.8, 1.0, 0.35))
				draw_arc(p.round(), r, 0, TAU, 16, WATER[2], 1.0)
				_px(p + Vector2(-2, -2), 2, Color.WHITE)
			"esfera":
				_circle(p, 4.5, Color("#2a1a20"))
				_circle(p, 3.5, Color("#f4f0f0"))
				draw_rect(Rect2((p + Vector2(-3.5, -3.5)).round(), Vector2(8, 3)), Color("#e84848"))
				_px(p, 2, Color("#2a1a20"))
	# zarpazos
	for s in slashes:
		var k: float = s.t / s.dur
		var c := Color(1, 1, 0.85, 1.0 - k * 0.8)
		var sgn := 1.0 if s.right else -1.0
		for i in 3:
			var o := Vector2((i - 1) * 8 * sgn, (i - 1) * 3)
			var a0: Vector2 = s.p + o + Vector2(-12 * sgn, -18)
			var a1: Vector2 = s.p + o + Vector2(12 * sgn, 14)
			var grow := clampf(k * 3.0, 0.0, 1.0)
			draw_line(a0.round(), a0.lerp(a1, grow).round(), c, 2.0)
			draw_line(a0.round() + Vector2(1, 0), a0.lerp(a1, grow).round() + Vector2(1, 0), Color(1, 0.6, 0.2, c.a * 0.7), 1.0)
	# textos
	for x in texts:
		var k: float = x.t / x.dur
		var y: float = -k * 18.0 if not x.big else -6.0 * minf(1.0, k * 4.0)
		var c: Color = x.col
		c.a = 1.0 if k < 0.7 else (1.0 - k) / 0.3
		var w := BitFont.width(x.s)
		BitFont.draw(self, x.s, x.p + Vector2(-w / 2.0, y), c, null, Color(0.1, 0.06, 0.12, c.a))
