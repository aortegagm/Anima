class_name Atk
extends Node2D
## Ataques dibujados a mano por código, a la resolución del juego (480 × 270):
## borde oscuro y 4–5 tonos, como el resto del pixel art. Nada de esto viene de PixelLab.
##   zarpazo · burbuja · ascua · chorro · colmillo ígneo · aura de fuego

var fx: Fx
var items: Array = []      # efectos vivos
var bits: Array = []       # partículas propias: lenguas de fuego, humo, burbujitas
var rng := RandomNumberGenerator.new()

const F_OUT := Color("#4a0f0c")
const FIRE := [Color("#7a1e14"), Color("#e0401a"), Color("#ff8a1e"), Color("#ffd84a"), Color("#fffbe0")]
const W_OUT := Color("#14305e")
const WATER := [Color("#1e4a9a"), Color("#2f7ad8"), Color("#5ab4f4"), Color("#a8e0ff"), Color("#f4fcff")]

func _ready() -> void:
	rng.seed = 11
	z_index = 55

# ---------------------------------------------------------------- llamadas
func zarpazo(p: Vector2, right := true) -> void:
	items.append({"k": "garra", "p": p, "s": 1.0 if right else -1.0, "t": 0.0, "dur": 0.46})
	await get_tree().create_timer(0.1).timeout
	fx.burst_sparks(p, Color("#fff4c0"), 10)
	_star(p, 0.18)

func burbuja(from: Vector2, to: Vector2, dur: float, arc := 10.0, r := 6.0, track: Node2D = null, off := Vector2.ZERO) -> void:
	var it := {"k": "burbuja", "a": from, "b": to, "t": 0.0, "dur": dur, "arc": arc, "r": r, "p": from}
	if track:
		it.track = track
		it.off = off
	items.append(it)
	await get_tree().create_timer(dur).timeout
	_pop(it.b, r)

func ascua(from: Vector2, to: Vector2, dur: float, arc := 4.0, track: Node2D = null, off := Vector2.ZERO) -> Vector2:
	var it := {"k": "ascua", "a": from, "b": to, "t": 0.0, "dur": dur, "arc": arc, "p": from, "d": (to - from).normalized()}
	if track:
		it.track = track
		it.off = off
	items.append(it)
	await get_tree().create_timer(dur).timeout
	return it.b

func estallido_fuego(p: Vector2, n := 7, size := 1.0) -> void:
	for i in n:
		var a := -PI / 2 + rng.randf_range(-1.3, 1.3)
		bits.append({"k": "lengua", "p": p, "v": Vector2(cos(a), sin(a)) * rng.randf_range(30, 70) * size, "life": rng.randf_range(0.3, 0.5), "max": 0.5, "s": rng.randf_range(0.8, 1.3) * size})
	for i in 4:
		bits.append({"k": "humo", "p": p + Vector2(rng.randf_range(-8, 8), rng.randf_range(-6, 2)), "v": Vector2(rng.randf_range(-8, 8), rng.randf_range(-22, -12)), "life": 0.8, "max": 0.8, "s": rng.randf_range(3, 5)})
	fx.burst_fire(p, 14, 50)

func chorro(from: Vector2, to: Vector2, dur: float, src: Node2D = null, src_off := Vector2.ZERO, dst: Node2D = null, dst_off := Vector2.ZERO) -> void:
	var it := {"k": "chorro", "a": from, "b": to, "t": 0.0, "dur": dur}
	if src:
		it.src = src
		it.so = src_off
	if dst:
		it.dst = dst
		it.do = dst_off
	items.append(it)
	await get_tree().create_timer(dur).timeout

func colmillo(p: Vector2) -> void:
	items.append({"k": "colmillo", "p": p, "t": 0.0, "dur": 0.36})
	await get_tree().create_timer(0.2).timeout
	_star(p, 0.22, 1.6)
	estallido_fuego(p, 10, 1.3)
	fx.ring(p + Vector2(0, 10), Color("#ffd84a"), 6, 40, 0.35, 2.0)

func aura(p: Vector2, dur := 1.4) -> void:
	items.append({"k": "aura", "p": p, "t": 0.0, "dur": dur})

func _star(p: Vector2, dur: float, size := 1.0) -> void:
	items.append({"k": "estrella", "p": p, "t": 0.0, "dur": dur, "s": size})

func _pop(p: Vector2, r: float) -> void:
	items.append({"k": "pop", "p": p, "t": 0.0, "dur": 0.22, "r": r})
	for i in 8:
		var a := TAU * i / 8.0 + rng.randf_range(-0.2, 0.2)
		fx.p_add(p + Vector2(cos(a), sin(a)) * r, Vector2(cos(a), sin(a) - 0.6) * rng.randf_range(40, 80), rng.randf_range(0.3, 0.5), WATER[rng.randi_range(2, 4)], rng.randf_range(1, 2), 220, "gota")

# ---------------------------------------------------------------- bucle
func _process(dt: float) -> void:
	for it in items:
		it.t += dt
		if it.has("track"):
			it.b = it.track.position + it.off
		if it.has("src"):
			it.a = it.src.position + it.so
		if it.has("dst"):
			it.b = it.dst.position + it.do
		if it.has("arc"):
			var k: float = clampf(it.t / it.dur, 0.0, 1.0)
			it.p = it.a.lerp(it.b, k) + Vector2(0, -sin(k * PI) * it.arc)
		match it.k:
			"ascua":
				var nd: Vector2 = (it.b - it.a)
				if nd.length() > 1.0:
					it.d = nd.normalized()
				if rng.randf() < 0.9:
					fx.p_add(it.p - it.d * 8 + Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2)), -it.d * 20 + Vector2(rng.randf_range(-10, 10), rng.randf_range(-25, -5)), rng.randf_range(0.2, 0.4), FIRE[rng.randi_range(2, 4)], rng.randf_range(1, 2), -30, "fuego", 1.0)
				if rng.randf() < 0.25:
					bits.append({"k": "humo", "p": it.p - it.d * 12, "v": Vector2(0, -14), "life": 0.5, "max": 0.5, "s": 2.5})
			"burbuja":
				if rng.randf() < 0.18:
					bits.append({"k": "burbujita", "p": it.p + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3)), "v": Vector2(0, -16), "life": 0.4, "max": 0.4, "s": 1.5})
			"chorro":
				var b: Vector2 = it.b
				if rng.randf() < 0.7:
					fx.burst_water(b + Vector2(rng.randf_range(-3, 3), rng.randf_range(-4, 4)), 2)
				if fmod(it.t, 0.14) < dt:
					fx.ring(b + Vector2(0, 2), WATER[3], 4, 18, 0.25, 1.0, 0.8)
			"aura":
				if it.t < it.dur - 0.2:
					for i in 2:
						var a := rng.randf() * TAU
						bits.append({"k": "lengua", "p": it.p + Vector2(cos(a) * 16, sin(a) * 6), "v": Vector2(0, rng.randf_range(-60, -35)), "life": rng.randf_range(0.35, 0.6), "max": 0.6, "s": rng.randf_range(0.7, 1.1)})
	items = items.filter(func(it): return it.t < it.dur)
	for b in bits:
		b.p += b.v * dt
		b.life -= dt
		if b.k == "humo":
			b.v *= 0.96
			b.s += dt * 6.0
	bits = bits.filter(func(b): return b.life > 0.0)
	queue_redraw()

# ---------------------------------------------------------------- dibujo
func _poly(pts: PackedVector2Array, c: Color) -> void:
	# redondea a píxeles, quita puntos repetidos y, si el polígono quedó muy fino para
	# triangularse, lo dibuja como línea
	var r := PackedVector2Array()
	for p in pts:
		var q := p.round()
		if r.is_empty() or r[r.size() - 1] != q:
			r.append(q)
	if r.size() > 1 and r[0] == r[r.size() - 1]:
		r.remove_at(r.size() - 1)
	if r.size() < 3:
		if r.size() == 2:
			draw_line(r[0], r[1], c, 1.0)
		return
	if Geometry2D.triangulate_polygon(r).is_empty():
		r.append(r[0])
		draw_polyline(r, c, 1.0)
		return
	draw_colored_polygon(r, c)

func _ellipse(c: Vector2, rx: float, ry: float, col: Color, n := 20) -> void:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	_poly(pts, col)

## Gota/lengua de fuego: cabeza redonda en `p`, punta hacia `-dir`.
func _tear(p: Vector2, dir: Vector2, length: float, w: float, col: Color, wiggle := 0.0) -> void:
	var n := dir.orthogonal()
	var pts := PackedVector2Array()
	for i in 9:
		var a := PI * i / 8.0 - PI / 2
		pts.append(p + (dir * cos(a) + n * sin(a)) * w)
	var tip := p - dir * length + n * wiggle
	pts.append(p - dir * length * 0.5 - n * w * 0.55 + n * wiggle * 0.5)
	pts.append(tip)
	pts.append(p - dir * length * 0.5 + n * w * 0.55 + n * wiggle * 0.5)
	# reordenar: semicírculo delantero, luego costado, punta y el otro costado
	var ordered := PackedVector2Array()
	for i in 9:
		ordered.append(pts[i])
	ordered.append(pts[11])
	ordered.append(pts[10])
	ordered.append(pts[9])
	_poly(ordered, col)

func _fireball(p: Vector2, d: Vector2, t: float, s := 1.0) -> void:
	var wig := sin(t * 38.0) * 2.0
	_tear(p, d, 20 * s, 8 * s, F_OUT, wig)
	_tear(p, d, 17 * s, 7 * s, FIRE[1], wig)
	_tear(p + d * 1.0, d, 13 * s, 5.5 * s, FIRE[2], wig * 0.7)
	_tear(p + d * 2.0, d, 8 * s, 3.8 * s, FIRE[3], wig * 0.4)
	_ellipse(p + d * 2.5, 2.0 * s, 2.0 * s, FIRE[4], 10)

func _flame(p: Vector2, s: float, k: float) -> void:
	# lengua de fuego que sube (punta hacia arriba); k = vida restante 0..1
	var sz := s * (0.4 + k * 0.8)
	var d := Vector2(0, 1)
	var wig := sin(p.x * 0.7 + k * 20.0) * 1.5
	_tear(p, d, 12 * sz, 4.5 * sz, F_OUT, wig)
	_tear(p, d, 10 * sz, 3.6 * sz, FIRE[1] if k > 0.3 else FIRE[0], wig)
	if k > 0.25:
		_tear(p + Vector2(0, 0.5), d, 7 * sz, 2.5 * sz, FIRE[2], wig * 0.6)
	if k > 0.5:
		_tear(p + Vector2(0, 1), d, 4 * sz, 1.4 * sz, FIRE[3], wig * 0.3)

## Arco que se afina en las puntas (para garras y mandíbulas).
func _arc_band(c: Vector2, rad: float, a0: float, a1: float, wmax: float, col: Color, sx := 1.0) -> void:
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var n := 14
	for i in n + 1:
		var k := float(i) / n
		var a := lerpf(a0, a1, k)
		var w := wmax * sin(k * PI)
		var dir := Vector2(cos(a) * sx, sin(a))
		outer.append(c + dir * (rad + w * 0.5))
		inner.append(c + dir * (rad - w * 0.5))
	inner.reverse()
	_poly(outer + inner, col)

func _bubble(p: Vector2, r: float, t: float) -> void:
	var wob := sin(t * 16.0) * 0.12
	var rx := r * (1.0 + wob)
	var ry := r * (1.0 - wob)
	_ellipse(p, rx + 1, ry + 1, W_OUT)
	_ellipse(p, rx, ry, Color(0.42, 0.72, 0.98))
	_ellipse(p + Vector2(0.5, 0.8), rx - 1.5, ry - 1.5, Color(0.62, 0.86, 1.0))
	_ellipse(p + Vector2(1, 1.5), rx - 3.0, ry - 3.0, Color(0.5, 0.8, 1.0))
	_arc_band(p, r - 2.0, PI * 1.05, PI * 1.55, 1.6, WATER[4])
	draw_rect(Rect2((p + Vector2(r * 0.25, r * 0.3)).round(), Vector2(1, 1)), WATER[4])

func _draw() -> void:
	# humo y burbujitas detrás
	for b in bits:
		var k: float = b.life / b.max
		if b.k == "humo":
			var c := Color("#6a6070") if k > 0.5 else Color("#8a8090")
			c.a = 0.75 * k
			_ellipse(b.p, b.s, b.s * 0.8, c, 10)
		elif b.k == "burbujita":
			_ellipse(b.p, 1.5, 1.5, W_OUT, 8)
			draw_rect(Rect2(b.p.round() - Vector2(0, 1), Vector2(1, 1)), WATER[4])
	for it in items:
		var t: float = it.t
		match it.k:
			"garra":
				var s: float = it.s
				for i in 3:
					var ti := i * 0.05
					var g := clampf((t - ti) / 0.1, 0.0, 1.0)
					if g <= 0.0:
						continue
					var shrink := clampf(1.0 - (t - 0.24 - ti) / 0.18, 0.0, 1.0)
					if shrink <= 0.0:
						continue
					var c: Vector2 = it.p + Vector2((i - 1) * 9 * s - 18 * s, (i - 1) * 4 - 2)
					var a0 := -1.15
					var a1 := lerpf(a0, 1.05, g)
					var w := 7.5 * shrink
					_arc_band(c, 29, a0, a1, w + 2.0, F_OUT, s)
					_arc_band(c, 29, a0, a1, w + 0.6, FIRE[1], s)
					_arc_band(c, 29, a0, a1, w * 0.75, FIRE[2], s)
					_arc_band(c, 29.5, a0, a1, w * 0.45, FIRE[3], s)
					_arc_band(c, 30, a0, a1, w * 0.2, FIRE[4], s)
			"burbuja":
				_bubble(it.p, it.r, t)
			"pop":
				var k: float = t / it.dur
				var r: float = it.r + k * 8.0
				for i in 8:
					var a := TAU * i / 8.0
					var q: Vector2 = it.p + Vector2(cos(a), sin(a)) * r
					draw_rect(Rect2(q.round(), Vector2(2, 1) if i % 2 == 0 else Vector2(1, 2)), WATER[4] if k < 0.5 else WATER[3])
			"ascua":
				_fireball(it.p, it.d, t, 1.45)
			"chorro":
				var a: Vector2 = it.a
				var b: Vector2 = it.b
				var grow := clampf(t / 0.14, 0.0, 1.0)
				var fade := clampf((it.dur - t) / 0.18, 0.0, 1.0)
				var end := a.lerp(b, grow)
				var dir := (b - a).normalized()
				var nrm := dir.orthogonal()
				var steps := 22
				var layers := [[11.0, W_OUT], [9.8, WATER[0]], [7.6, WATER[1]], [5.0, WATER[2]], [2.4, WATER[3]]]
				for L in layers:
					var up := PackedVector2Array()
					var dn := PackedVector2Array()
					for i in steps + 1:
						var k := float(i) / steps
						var wv := sin(k * 13.0 - t * 42.0) * 1.3 * k
						var w: float = L[0] * fade * (0.5 + 0.5 * k) + sin(k * 9.0 - t * 30.0) * 0.8
						var q := a.lerp(end, k) + nrm * wv
						up.append(q + nrm * w)
						dn.append(q - nrm * w)
					dn.reverse()
					_poly(up + dn, L[1])
				# corriente: rayitas blancas que avanzan por el chorro
				for j in 6:
					var k := fmod(float(j) / 6.0 + t * 3.2, 1.0)
					if k > grow:
						continue
					var q := a.lerp(end, k) + nrm * (sin(k * 13.0 - t * 42.0) * 1.3 * k + (j % 3 - 1) * 1.5)
					draw_rect(Rect2(q.round(), Vector2(4 if absf(dir.x) > 0.5 else 1, 1)), WATER[4])
				# boca del chorro y espuma del impacto
				_ellipse(a, 6.0 * fade, 5.0 * fade, W_OUT, 12)
				_ellipse(a, 5.0 * fade, 4.0 * fade, WATER[3], 12)
				if grow >= 1.0:
					for j in 5:
						var o := Vector2(sin(t * 30.0 + j * 1.7) * 8, cos(t * 26.0 + j * 2.3) * 9)
						var rr := 6.0 + sin(t * 20.0 + j) * 1.8
						_ellipse(b + o, rr + 1, rr + 1, W_OUT, 10)
						_ellipse(b + o, rr, rr, WATER[4] if j % 2 == 0 else WATER[3], 10)
			"colmillo":
				var k := clampf(t / 0.2, 0.0, 1.0)
				var gap := lerpf(32.0, 3.0, k * k)
				var fade := clampf(1.0 - (t - 0.2) / 0.12, 0.0, 1.0)
				if fade > 0.0:
					for jaw in [-1.0, 1.0]:
						var c: Vector2 = it.p + Vector2(0, jaw * gap)
						# mandíbula: banda curva; dientes: triángulos hacia el centro
						var col_list := [F_OUT, FIRE[1], FIRE[2], FIRE[3]]
						var ws := [7.0, 5.5, 3.8, 1.8]
						for li in 4:
							var w: float = ws[li] * fade
							var pts := PackedVector2Array()
							for i in 11:
								var u := float(i) / 10.0
								pts.append(c + Vector2(lerpf(-22, 22, u), jaw * (-sin(u * PI) * 8.0 - w * 0.5)))
							for i in 11:
								var u := 1.0 - float(i) / 10.0
								pts.append(c + Vector2(lerpf(-22, 22, u), jaw * (-sin(u * PI) * 8.0 + w * 0.5)))
							_poly(pts, col_list[li])
						for tooth in [-14.0, -5.0, 5.0, 14.0]:
							var base: Vector2 = c + Vector2(tooth, jaw * (-sin((tooth + 22.0) / 44.0 * PI) * 8.0 + 2.0))
							var tip: Vector2 = base + Vector2(0, -jaw * 7.0 * fade)
							_poly(PackedVector2Array([base + Vector2(-3, 0), base + Vector2(3, 0), tip]), F_OUT)
							_poly(PackedVector2Array([base + Vector2(-2, 0), base + Vector2(2, 0), tip - Vector2(0, -jaw)]), FIRE[4])
			"estrella":
				var k: float = t / it.dur
				var r: float = (6.0 + 14.0 * k) * it.s
				var w: float = (1.0 - k) * 3.0 * it.s
				var c: Vector2 = it.p
				for d in [Vector2(1, 0), Vector2(0, 1)]:
					var n := Vector2(-d.y, d.x)
					_poly(PackedVector2Array([c - d * r, c + n * w, c + d * r, c - n * w]), Color("#fff4c0"))
				_ellipse(c, 4.0 * (1.0 - k) * it.s, 4.0 * (1.0 - k) * it.s, Color.WHITE, 10)
	# lenguas de fuego delante
	for b in bits:
		if b.k == "lengua":
			_flame(b.p, b.s, b.life / b.max)
