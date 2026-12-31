class_name Ataques
extends RefCounted
## Galería de ataques (prueba 6): formas distintas para que cada ataque se sienta diferente.
## Usa las piezas de Efectos3D (depósito, luz pintada, cintas fijas), así no da tirones en el celular.
##
## Formas: bumerán, remolino de área, vórtice que atrae, rayo del cielo, cadena eléctrica,
## lluvia desde el cielo, onda de terremoto, meteoro, raíces desde el suelo, enjambre que persigue,
## esfera de sombra, runa mental, embestida, escudo y ola.

var fx: Efectos3D
var main: Node

const HOJA := [Color(0.85, 1, 0.6, 1), Color(0.45, 0.85, 0.3, 1), Color(0.2, 0.55, 0.15, 0)]
const VIENTO := [Color(1, 1, 1, 0.0), Color(0.85, 0.95, 1, 0.55), Color(0.7, 0.85, 1, 0)]
const RAYO := [Color(1, 1, 0.85, 1), Color(1, 0.9, 0.35, 1), Color(0.9, 0.6, 0.1, 0)]
const SOMBRA := [Color(0.55, 0.35, 0.9, 1), Color(0.25, 0.1, 0.45, 0.8), Color(0.05, 0.0, 0.1, 0)]
const MENTE := [Color(1, 0.85, 0.95, 1), Color(1, 0.45, 0.75, 0.9), Color(0.7, 0.2, 0.6, 0)]

func _init(f: Efectos3D, m: Node) -> void:
	fx = f
	main = m

func _g(c: Array) -> Gradient:
	return fx.grad(c)

func _base() -> Basis:
	return fx.mundo.cam3.global_transform.basis

func _arriba(p: Vector3, h: float) -> Vector3:
	return p + Vector3(0, h, 0)

# ---------------------------------------------------------------- 1. bumerán: Hoja Filo
## Dos hojas que giran, salen en curva hacia el rival, lo cortan y vuelven a quien las lanzó.
func hoja_filo(src: Actor, dst: Actor) -> void:
	var hojas: Array = []
	for s in [1.0, -1.0]:
		var h := fx._bill("fx_hoja", Color(0.65, 1, 0.45, 1), 0.55, false, true)
		fx.add_child(h)
		var tr := fx.trail(h, {"tex": "fx_hoja", "add": false, "n": 14, "life": 0.35, "v": Vector2(0.1, 0.4), "s": Vector2(0.15, 0.25), "grad": _g(HOJA)})
		hojas.append([h, tr, s])
	var dur := 0.95
	var t := 0.0
	var golpeo := false
	while t < dur:
		t += await fx._frame()
		var k := clampf(t / dur, 0.0, 1.0)
		var a := fx.boca(src)
		var b := fx.cuerpo(dst)
		var mid := a.lerp(b, 0.5)
		var lado := (b - a).cross(Vector3.UP).normalized()
		for e in hojas:
			var ang := k * TAU
			# elipse: sale por un lado, toca al rival a mitad de camino y vuelve por el otro
			var p: Vector3 = mid - (b - a) * 0.5 * cos(ang) + lado * sin(ang) * 1.3 * e[2] + Vector3(0, sin(ang) * 0.25, 0)
			e[0].position = p
			e[0].rotation = Vector3.ZERO
			(e[0] as MeshInstance3D).scale = Vector3(0.55, 0.55 * (0.6 + 0.4 * absf(sin(t * 30.0))), 0.55)
		if k > 0.5 and not golpeo:
			golpeo = true
			fx.golpe(b, Color(0.8, 1, 0.6), 0.9)
			fx.burst(b, {"tex": "fx_hoja", "add": false, "n": 14, "life": 0.7, "v": Vector2(2, 4), "g": Vector3(0, -3, 0), "damp": 2.0, "s": Vector2(0.12, 0.22), "grad": _g(HOJA)})
			main.al_golpear(src, dst)
	for e in hojas:
		e[1].emitting = false
		e[0].visible = false
		main.get_tree().create_timer(0.5).timeout.connect(fx._fin.bind(e[0]))

# ---------------------------------------------------------------- 2. remolino de área: Tornado
## Un tornado se forma sobre el rival: espiral en el suelo, columna de viento que gira y
## levanta polvo y hojas. Dura un rato y golpea varias veces.
func tornado(src: Actor, dst: Actor) -> void:
	var piv := Node3D.new()
	fx.add_child(piv)
	piv.position = fx.pies(dst)
	var esp := fx._plano("fx_espiral", Color(0.85, 0.95, 1, 0.0))
	esp.position = Vector3(0, 0.05, 0)
	piv.add_child(esp)
	var m: StandardMaterial3D = esp.material_override
	var embudo: Array = []
	for i in 5:
		var e := fx._plano("fx_espiral", Color(0.92, 0.97, 1, 0.0))
		e.position = Vector3(0, 0.25 + i * 0.5, 0)
		piv.add_child(e)
		embudo.append(e)
	var col := fx.trail(piv, {"tex": "fx_humo", "add": false, "n": 46, "life": 0.9, "ring": 0.55, "dir": Vector3.UP, "spread": 8.0, "v": Vector2(2.2, 3.2), "radial": -1.5, "s": Vector2(0.35, 0.7), "curve": fx.curva([Vector2(0, 0.4), Vector2(1, 1.6)]), "grad": _g([Color(0.8, 0.86, 0.92, 0.0), Color(0.75, 0.82, 0.9, 0.75), Color(0.85, 0.9, 0.95, 0)])})
	var hojas := fx.trail(piv, {"tex": "fx_hoja", "add": false, "n": 16, "life": 1.0, "ring": 0.9, "dir": Vector3.UP, "spread": 20.0, "v": Vector2(1.5, 3.0), "radial": -2.0, "s": Vector2(0.12, 0.2), "grad": _g(HOJA)})
	var polvo := fx.trail(piv, {"tex": "fx_humo", "add": false, "n": 12, "life": 0.6, "ring": 1.0, "dir": Vector3.UP, "spread": 40.0, "v": Vector2(0.5, 1.2), "radial": -3.0, "s": Vector2(0.4, 0.6), "grad": _g([Color(0.78, 0.68, 0.52, 0.5), Color(0.78, 0.68, 0.52, 0)])})
	var dur := 1.6
	var t := 0.0
	var golpes := 0
	var c0 := fx.pies(dst)
	while t < dur:
		t += await fx._frame()
		esp.rotation.y = -t * 9.0
		var on := clampf(t / 0.25, 0.0, 1.0) * clampf((dur - t) / 0.3, 0.0, 1.0)
		m.albedo_color.a = 0.75 * on
		esp.scale = Vector3.ONE * (0.6 + 0.5 * on)
		for i in embudo.size():
			var e: MeshInstance3D = embudo[i]
			e.rotation.y = -t * (11.0 - i) + i
			e.scale = Vector3.ONE * (0.35 + i * 0.22) * (0.4 + 0.6 * on)
			e.position.x = sin(t * 6.0 + i * 0.7) * 0.08 * i
			(e.material_override as StandardMaterial3D).albedo_color.a = (0.85 - i * 0.08) * on
		var dentro := _dentro(dst, c0, 1.3)
		dst.hop = (6.0 + sin(t * 9.0) * 4.0) if dentro else 0.0
		if t > 0.3 + golpes * 0.4 and golpes < 3:
			golpes += 1
			if main.al_golpear_zona(src, dst, c0, 1.3):
				fx.golpe(fx.cuerpo(dst), Color(0.85, 0.95, 1), 0.7)
	dst.hop = 0.0
	for e in embudo:
		e.visible = false
	col.emitting = false
	hojas.emitting = false
	polvo.emitting = false
	esp.visible = false
	main.get_tree().create_timer(1.1).timeout.connect(fx._fin.bind(piv))

# ---------------------------------------------------------------- 3. vórtice que atrae: Remolino
## Un remolino de agua en el suelo, entre los dos, que arrastra al rival hacia el centro.
func remolino(src: Actor, dst: Actor) -> void:
	var c := fx.pies(dst).lerp(fx.pies(src), 0.35)
	var piv := Node3D.new()
	fx.add_child(piv)
	piv.position = c
	var esp := fx._plano("fx_espiral", Color(0.4, 0.75, 1, 0.0))
	esp.position = Vector3(0, 0.06, 0)
	piv.add_child(esp)
	var esp2 := fx._plano("fx_espiral", Color(0.85, 0.97, 1, 0.0))
	esp2.position = Vector3(0, 0.07, 0)
	piv.add_child(esp2)
	var gotas := fx.trail(piv, {"tex": "fx_gota", "add": false, "n": 30, "life": 0.7, "ring": 1.3, "dir": Vector3.UP, "spread": 30.0, "v": Vector2(0.8, 2.0), "radial": -4.0, "g": Vector3(0, -4, 0), "s": Vector2(0.07, 0.13), "grad": _g([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])})
	fx.onda(c, Color(0.5, 0.8, 1, 0.9), 0.4, 2.4, 0.6)
	var l := fx.luz(c + Vector3(0, 0.5, 0), Color(0.4, 0.7, 1), 2.0, 3.5, 1.8)
	var dur := 1.6
	var t := 0.0
	var ini := dst.slide
	var hacia := (fx.pies(src) - fx.pies(dst))
	while t < dur:
		t += await fx._frame()
		var on := clampf(t / 0.3, 0.0, 1.0) * clampf((dur - t) / 0.35, 0.0, 1.0)
		(esp.material_override as StandardMaterial3D).albedo_color.a = 0.7 * on
		(esp2.material_override as StandardMaterial3D).albedo_color.a = 0.45 * on
		esp.rotation.y = t * 7.0
		esp2.rotation.y = t * 11.0 + 1.0
		esp.scale = Vector3.ONE * 1.3 * (0.5 + 0.5 * on)
		esp2.scale = Vector3.ONE * 0.8 * (0.5 + 0.5 * on)
		# arrastre: el rival se desliza hacia el centro y tambalea
		var k := clampf(t / dur, 0.0, 1.0)
		dst.slide = ini + Vector2(hacia.x * 32.0, hacia.z * 20.0) * 0.35 * sin(k * PI) * 0.9 + Vector2(sin(t * 25.0) * 2.0, 0)
	dst.slide = ini
	main.al_golpear(src, dst)
	fx.burst(fx.cuerpo(dst), {"tex": "fx_gota", "add": false, "n": 20, "life": 0.6, "v": Vector2(2, 4), "g": Vector3(0, -9, 0), "s": Vector2(0.08, 0.15), "grad": _g([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])})
	gotas.emitting = false
	esp.visible = false
	esp2.visible = false
	main.get_tree().create_timer(0.8).timeout.connect(fx._fin.bind(piv))

# ---------------------------------------------------------------- rayos (cinta quebrada)
func _zigzag(a: Vector3, b: Vector3, n: int, amp: float, seed_i: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_i
	var bs := _base()
	var pts: Array = []
	for i in n:
		var k := float(i) / (n - 1)
		var p := a.lerp(b, k)
		if i > 0 and i < n - 1:
			p += bs.x * r.randf_range(-amp, amp) + Vector3(0, r.randf_range(-amp, amp) * 0.4, 0)
		pts.append(p)
	return pts

func _chispazo(a: Vector3, b: Vector3, ancho: float, vida: float, col: Color, n := 10, amp := 0.35) -> void:
	var c1 := fx._cinta("fx_rayo", true)
	var c2 := fx._cinta("fx_rayo", true)
	var t := 0.0
	var fwd := -_base().z
	var sd := randi()
	while t < vida:
		t += await fx._frame()
		var fade := 1.0 - clampf(t / vida, 0.0, 1.0)
		# el rayo cambia de forma 3 veces mientras dura
		var pts := _zigzag(a, b, n, amp, sd + int(t * 30.0))
		var w: Array = []
		var u: Array = []
		for i in n:
			w.append(ancho * (0.7 + 0.3 * fade))
			u.append(float(i) / (n - 1))
		c1.trazar(pts, w, u, Color(col.r, col.g, col.b, fade), fwd)
		c2.trazar(pts, w.map(func(x): return x * 0.35), u, Color(1, 1, 1, fade), fwd)
	fx._fin(c1)
	fx._fin(c2)

## 4. rayo del cielo: Rayo. Se oscurece, aparece una marca en el suelo y cae un relámpago.
func rayo(src: Actor, dst: Actor) -> void:
	var p := fx.pies(dst)
	fx.onda(p, Color(1, 0.95, 0.5, 0.8), 1.4, 0.5, 0.35)
	fx.burst(fx.boca(src), {"tex": "fx_chispa", "n": 14, "life": 0.35, "v": Vector2(1.5, 3), "damp": 4.0, "s": Vector2(0.1, 0.18), "grad": _g(RAYO)})
	await main.wait(0.32)
	var cielo := p + Vector3(0.3, 8.0, -1.0)
	main.ui.flash(Color(1, 1, 0.85), 0.15)
	var blanco := p + Vector3(0, 0.6, 0)
	_chispazo(cielo, blanco, 1.1, 0.36, Color(1, 0.92, 0.5), 14, 0.5)
	_chispazo(cielo + Vector3(0.4, 0, 0), blanco, 0.35, 0.22, Color(1, 0.85, 0.4), 12, 0.7)
	fx.glow(blanco, Color(1, 1, 0.8, 1), 1.6, 0.3, 2.0)
	fx.luz(p + Vector3(0, 1, 0), Color(1, 0.95, 0.6), 6.0, 6.0, 0.5)
	fx.onda(p, Color(1, 0.9, 0.4, 1), 0.3, 2.6, 0.45)
	fx.burst(p + Vector3(0, 0.2, 0), {"tex": "fx_chispa", "n": 30, "life": 0.6, "v": Vector2(3, 7), "g": Vector3(0, -9, 0), "s": Vector2(0.1, 0.2), "grad": _g(RAYO)})
	fx.burst(p + Vector3(0, 0.2, 0), {"tex": "fx_humo", "add": false, "n": 8, "life": 1.0, "r": 0.3, "v": Vector2(0.3, 1), "g": Vector3(0, 1, 0), "s": Vector2(0.6, 1), "grad": _g([Color(0.4, 0.38, 0.36, 0.5), Color(0.5, 0.5, 0.5, 0)])})
	main.al_golpear_zona(src, dst, p, 1.0)
	main.shake = 10.0

## 5. cadena: Onda Estática. El chispazo salta de quien ataca al rival y del rival a puntos
## cercanos (en un combate con más rivales, saltaría de uno a otro).
func cadena(src: Actor, dst: Actor) -> void:
	var a := fx.boca(src)
	var b := fx.cuerpo(dst)
	var bs := _base()
	var saltos := [a, b, b + bs.x * 1.6 + Vector3(0, -0.4, 0.8), b + bs.x * 0.6 + Vector3(0, -0.5, -1.4), b - bs.x * 1.2 + Vector3(0, -0.4, 0.6)]
	for i in saltos.size() - 1:
		_chispazo(saltos[i], saltos[i + 1], 0.35, 0.28, Color(1, 0.9, 0.4), 8, 0.25)
		fx.glow(saltos[i + 1], Color(1, 0.95, 0.6, 1), 0.7, 0.2, 1.8)
		fx.burst(saltos[i + 1], {"tex": "fx_chispa", "n": 10, "life": 0.35, "v": Vector2(2, 4), "damp": 4.0, "s": Vector2(0.08, 0.15), "grad": _g(RAYO)})
		if i == 0:
			main.al_golpear(src, dst)
			fx.luz(b, Color(1, 0.95, 0.6), 3.0, 3.5, 0.3)
		await main.wait(0.1)

# ---------------------------------------------------------------- 6. lluvia: Lluvia de Brasas
## Una nube de brasas sobre la zona del rival: caen muchas y cada una revienta al tocar el suelo.
func lluvia_brasas(src: Actor, dst: Actor) -> void:
	var c := fx.pies(dst)
	fx.burst(fx.boca(src) + Vector3(0, 0.3, 0), {"tex": "fx_llama", "frames": 8, "n": 16, "life": 0.5, "dir": Vector3.UP, "spread": 20.0, "v": Vector2(4, 7), "s": Vector2(0.35, 0.6), "grad": fx.grad(Efectos3D.FUEGO)})
	fx.onda(c, Color(1, 0.5, 0.2, 0.6), 1.8, 1.6, 1.4)
	await main.wait(0.35)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in 14:
		var p := c + Vector3(r.randf_range(-1.4, 1.4), 0, r.randf_range(-1.0, 1.0))
		_brasa(p, 0.35)
		if i % 5 == 2:
			main.al_golpear_zona(src, dst, c, 1.6)
		await main.wait(0.06)

func _brasa(p: Vector3, dur: float) -> void:
	var b := fx._bill("fx_glow", Color(1, 0.6, 0.2, 1), 0.45)
	fx.add_child(b)
	var tr := fx.trail(b, {"tex": "fx_llama", "frames": 8, "n": 10, "life": 0.25, "v": Vector2(0.1, 0.3), "g": Vector3(0, 2, 0), "s": Vector2(0.2, 0.35), "grad": fx.grad(Efectos3D.FUEGO)})
	var a := p + Vector3(-0.6, 5.0, 0)
	var t := 0.0
	while t < dur:
		t += await fx._frame()
		b.position = a.lerp(p, clampf(t / dur, 0.0, 1.0))
	tr.emitting = false
	b.visible = false
	main.get_tree().create_timer(0.4).timeout.connect(fx._fin.bind(b))
	fx.glow(p + Vector3(0, 0.15, 0), Color(1, 0.6, 0.2, 0.9), 0.7, 0.25, 1.8)
	fx.burst(p + Vector3(0, 0.1, 0), {"tex": "fx_chispa", "n": 6, "life": 0.4, "v": Vector2(1.5, 3), "g": Vector3(0, -6, 0), "s": Vector2(0.07, 0.12), "grad": fx.grad(Efectos3D.FUEGO)})
	fx.onda(p, Color(1, 0.5, 0.2, 0.7), 0.1, 0.7, 0.3)

# ---------------------------------------------------------------- 7. onda en el suelo: Terremoto
## El atacante golpea el suelo: el suelo se agrieta en ondas y saltan piedras en línea hasta el rival.
func terremoto(src: Actor, dst: Actor) -> void:
	src.hop = 18.0
	var tw := main.create_tween()
	tw.tween_property(src, "hop", 0.0, 0.18).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await main.wait(0.18)
	var a := fx.pies(src)
	var b := fx.pies(dst)
	main.shake = 14.0
	main.kick(0.6)
	fx.onda(a, Color(0.85, 0.7, 0.45, 1), 0.3, 3.5, 0.7, "fx_anillo", false)
	fx.onda(a, Color(1, 0.9, 0.6, 0.7), 0.3, 2.0, 0.4)
	for i in 6:
		var p := a.lerp(b, float(i + 1) / 6.0)
		fx.burst(p + Vector3(0, 0.1, 0), {"tex": "fx_roca", "add": false, "n": 5, "life": 0.7, "r": 0.2, "dir": Vector3.UP, "spread": 25.0, "v": Vector2(3, 5.5), "g": Vector3(0, -14, 0), "s": Vector2(0.18, 0.32), "curve": fx.curva([Vector2(0, 1), Vector2(1, 1)]), "grad": _g([Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])})
		fx.burst(p + Vector3(0, 0.1, 0), {"tex": "fx_humo", "add": false, "n": 4, "life": 0.7, "r": 0.25, "v": Vector2(0.4, 1.2), "g": Vector3(0, 0.6, 0), "s": Vector2(0.4, 0.7), "grad": _g([Color(0.78, 0.68, 0.52, 0.6), Color(0.78, 0.68, 0.52, 0)])})
		await main.wait(0.05)
	main.al_golpear(src, dst)
	dst.hop = 14.0
	main.create_tween().tween_property(dst, "hop", 0.0, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BOUNCE)

# ---------------------------------------------------------------- 8. meteoro: Avalancha
## Una roca grande cae del cielo: primero su sombra crece en el suelo, después el impacto.
func meteoro(src: Actor, dst: Actor) -> void:
	var p := fx.pies(dst)
	var sombra := fx._plano("fx_glow", Color(0, 0, 0, 0.0), false)
	sombra.position = Vector3(p.x, 0.05, p.z)
	fx.add_child(sombra)
	var m: StandardMaterial3D = sombra.material_override
	var roca := fx._bill("fx_roca", Color(1, 1, 1, 1), 2.4, false, true)
	fx.add_child(roca)
	var brillo := fx._bill("fx_glow", Color(1, 0.55, 0.2, 0.9), 3.0)
	fx.add_child(brillo)
	var llamas := fx.trail(roca, {"tex": "fx_llama", "frames": 8, "n": 30, "life": 0.35, "r": 0.4, "v": Vector2(0.2, 0.8), "g": Vector3(0, 3, 0), "s": Vector2(0.5, 0.9), "grad": fx.grad(Efectos3D.FUEGO)})
	var tr := fx.trail(roca, {"tex": "fx_humo", "add": false, "n": 14, "life": 0.4, "r": 0.3, "v": Vector2(0.1, 0.4), "s": Vector2(0.4, 0.7), "grad": _g([Color(0.7, 0.62, 0.5, 0.5), Color(0.7, 0.62, 0.5, 0)])})
	# aviso: la sombra crece en el suelo antes de que se vea la roca (da tiempo a salir)
	roca.visible = false
	brillo.visible = false
	llamas.emitting = false
	tr.emitting = false
	var t := 0.0
	while t < 0.55:
		t += await fx._frame()
		var ka := clampf(t / 0.55, 0.0, 1.0)
		m.albedo_color.a = 0.75 * ka
		sombra.scale = Vector3.ONE * (0.3 + 0.5 * ka)
	roca.position = p + Vector3(1.2, 6.5, -0.8)
	brillo.position = roca.position
	roca.visible = true
	brillo.visible = true
	llamas.emitting = true
	tr.emitting = true
	var dur := 0.6
	t = 0.0
	var alto := p + Vector3(1.2, 6.5, -0.8)
	while t < dur:
		t += await fx._frame()
		var k := clampf(t / dur, 0.0, 1.0)
		roca.position = alto.lerp(p + Vector3(0, 0.5, 0), k * k)
		roca.scale = Vector3.ONE * (2.0 + 0.6 * k)
		brillo.position = roca.position
		m.albedo_color.a = 0.75 + 0.2 * k
		sombra.scale = Vector3.ONE * (0.8 + 0.5 * k)
	tr.emitting = false
	llamas.emitting = false
	roca.visible = false
	fx._fin(brillo)
	fx._fin(sombra)
	main.get_tree().create_timer(0.5).timeout.connect(fx._fin.bind(roca))
	var c := p + Vector3(0, 0.5, 0)
	main.shake = 16.0
	main.kick(0.8)
	main.al_golpear_zona(src, dst, p, 1.1)
	fx.glow(c, Color(1, 0.9, 0.7, 0.8), 1.4, 0.2, 2.0)
	fx.burst(c, {"tex": "fx_roca", "add": false, "n": 16, "life": 0.9, "r": 0.3, "dir": Vector3.UP, "spread": 70.0, "v": Vector2(3, 7), "g": Vector3(0, -14, 0), "s": Vector2(0.2, 0.42), "curve": fx.curva([Vector2(0, 1), Vector2(1, 1)]), "grad": _g([Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])})
	fx.burst(c, {"tex": "fx_humo", "add": false, "n": 14, "life": 1.3, "r": 0.5, "v": Vector2(0.8, 2.2), "damp": 2.0, "g": Vector3(0, 0.5, 0), "s": Vector2(0.7, 1.2), "grad": _g([Color(0.78, 0.68, 0.52, 0.7), Color(0.8, 0.75, 0.68, 0)])})
	fx.onda(p, Color(0.85, 0.7, 0.45, 1), 0.4, 3.0, 0.6, "fx_anillo", false)

# ---------------------------------------------------------------- 9. raíces: Látigo Cepa
## Raíces que brotan del suelo bajo el rival, lo atrapan un momento y lo azotan.
func raices(src: Actor, dst: Actor) -> void:
	var p := fx.pies(dst)
	fx.burst(p + Vector3(0, 0.1, 0), {"tex": "fx_humo", "add": false, "n": 8, "ring": 0.6, "life": 0.6, "v": Vector2(0.3, 1), "s": Vector2(0.4, 0.6), "grad": _g([Color(0.55, 0.42, 0.28, 0.6), Color(0.55, 0.42, 0.28, 0)])})
	var bs := _base()
	var fwd := -bs.z
	var cintas: Array = []
	var brotes: Array = []
	for i in 4:
		cintas.append(fx._cinta("fx_tajo", false))
		brotes.append(fx._cinta("fx_tajo", false))
	var dur := 0.9
	var t := 0.0
	var golpeo := false
	while t < dur:
		t += await fx._frame()
		var k := clampf(t / 0.3, 0.0, 1.0)
		var fade := clampf((dur - t) / 0.25, 0.0, 1.0)
		for i in 4:
			var ang := float(i) / 4.0 * TAU + 0.4
			var base := p + Vector3(cos(ang) * 0.7, 0.0, sin(ang) * 0.45)
			var pts: Array = []
			var w: Array = []
			var u: Array = []
			for j in 10:
				var q := float(j) / 9.0 * k
				# sube en curva hacia el rival y se enrosca
				var pp := base.lerp(p + Vector3(0, 0.6, 0), q * 0.9) + Vector3(0, sin(q * PI) * 0.8, 0) + bs.x * sin(q * 6.0 + t * 8.0 + i) * 0.12
				pts.append(pp)
				w.append(0.5 * (1.0 - float(j) / 9.0 * 0.65))
				u.append(0.3 + float(j) / 9.0 * 0.7)
			cintas[i].trazar(pts, w, u, Color(0.3, 0.19, 0.08, fade), fwd)
			brotes[i].trazar(pts, w.map(func(x): return x * 0.45), u, Color(0.55, 0.85, 0.3, fade), fwd)
		if t > 0.3 and not golpeo:
			golpeo = true
			if main.al_golpear_zona(src, dst, p, 1.0):
				fx.burst(fx.cuerpo(dst), {"tex": "fx_hoja", "add": false, "n": 10, "life": 0.6, "v": Vector2(1.5, 3), "g": Vector3(0, -4, 0), "s": Vector2(0.12, 0.2), "grad": _g(HOJA)})
	for c in cintas + brotes:
		fx._fin(c)

# ---------------------------------------------------------------- 10. enjambre: Zumbido
## Un enjambre de lucecitas sale del atacante y persigue al rival dando vueltas antes de picar.
func enjambre(src: Actor, dst: Actor) -> void:
	var bichos: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for i in 9:
		var b := fx._bill("fx_glow", Color(0.85, 1, 0.35, 1), 0.28)
		fx.add_child(b)
		bichos.append([b, r.randf() * TAU, r.randf_range(0.7, 1.3)])
	var dur := 1.1
	var t := 0.0
	var golpes := 0
	while t < dur:
		t += await fx._frame()
		var k := clampf(t / dur, 0.0, 1.0)
		var a := fx.boca(src)
		var b := fx.cuerpo(dst)
		for e in bichos:
			var kk := clampf(k * e[2], 0.0, 1.0)
			var orb := (1.0 - kk) * 0.9 + 0.25
			var ang: float = e[1] + t * 14.0 * e[2]
			e[0].position = a.lerp(b, kk) + Vector3(cos(ang) * orb, sin(ang * 1.3) * orb * 0.6 + 0.2, sin(ang) * orb * 0.5)
			e[0].scale = Vector3.ONE * (0.22 + 0.08 * sin(t * 40.0 + e[1]))
		if k > 0.6 + golpes * 0.12 and golpes < 3:
			golpes += 1
			main.al_golpear(src, dst)
			fx.burst(b, {"tex": "fx_chispa", "n": 8, "life": 0.3, "v": Vector2(2, 4), "damp": 4.0, "s": Vector2(0.08, 0.14), "grad": _g([Color(1, 1, 0.7, 1), Color(0.7, 1, 0.3, 0)])})
	for e in bichos:
		fx._fin(e[0])

# ---------------------------------------------------------------- 11. esfera de sombra: Bola Sombra
## Una esfera oscura crece frente al atacante, viaja lenta y pesada, y estalla en humo morado.
func bola_sombra(src: Actor, dst: Actor) -> void:
	var b := Node3D.new()
	fx.add_child(b)
	b.position = fx.boca(src)
	var halo := fx._bill("fx_glow", Color(0.55, 0.3, 0.95, 0.8), 0.2)
	b.add_child(halo)
	var nucleo := fx._bill("fx_glow", Color(0.05, 0.0, 0.1, 1), 0.2, false, true)
	b.add_child(nucleo)
	var tr := fx.trail(b, {"tex": "fx_humo", "add": false, "n": 24, "life": 0.6, "r": 0.25, "v": Vector2(0.1, 0.5), "s": Vector2(0.35, 0.6), "curve": fx.curva([Vector2(0, 0.8), Vector2(1, 0.2)]), "grad": _g([Color(0.25, 0.1, 0.4, 0.7), Color(0.1, 0.02, 0.2, 0)])})
	var t := 0.0
	while t < 0.35:
		t += await fx._frame()
		var k := t / 0.35
		halo.scale = Vector3.ONE * 1.3 * k
		nucleo.scale = Vector3.ONE * 0.75 * k
	fx.burst(b.position, {"tex": "fx_glow", "n": 14, "life": 0.3, "r": 1.0, "v": Vector2(0, 0), "radial": -14.0, "s": Vector2(0.08, 0.12), "grad": _g(SOMBRA)})
	var a := b.position
	t = 0.0
	var dur := 0.7
	while t < dur:
		t += await fx._frame()
		var k := clampf(t / dur, 0.0, 1.0)
		b.position = a.lerp(fx.cuerpo(dst), k)
		halo.scale = Vector3.ONE * (1.3 + 0.12 * sin(t * 30.0))
	tr.emitting = false
	halo.visible = false
	nucleo.visible = false
	main.get_tree().create_timer(0.8).timeout.connect(fx._fin.bind(b))
	var c := fx.cuerpo(dst)
	main.al_golpear(src, dst)
	fx.glow(c, Color(0.6, 0.35, 1, 0.9), 1.6, 0.35, 2.0)
	fx.burst(c, {"tex": "fx_humo", "add": false, "n": 16, "life": 1.0, "r": 0.4, "v": Vector2(1.5, 3), "damp": 3.0, "s": Vector2(0.5, 0.9), "grad": _g([Color(0.3, 0.12, 0.5, 0.8), Color(0.1, 0.02, 0.2, 0)])})
	fx.onda(fx.pies(dst), Color(0.55, 0.3, 0.95, 0.9), 0.3, 2.2, 0.5)
	fx.luz(c, Color(0.6, 0.3, 1), 3.0, 4.0, 0.5)

# ---------------------------------------------------------------- 12. runa mental: Psicorrayo
## Aparece una runa rosa bajo el rival, gira, y de ella sube una columna de ondas mentales.
func runa(src: Actor, dst: Actor) -> void:
	var p := fx.pies(dst)
	var r1 := fx._plano("fx_runa", Color(1, 0.5, 0.8, 0.0))
	r1.position = Vector3(p.x, 0.06, p.z)
	fx.add_child(r1)
	var m: StandardMaterial3D = r1.material_override
	fx.glow(fx.boca(src), Color(1, 0.5, 0.8, 1), 0.6, 0.3, 2.0, "fx_anillo")
	var t := 0.0
	var dur := 1.2
	var golpeo := false
	while t < dur:
		t += await fx._frame()
		var on := clampf(t / 0.25, 0.0, 1.0) * clampf((dur - t) / 0.3, 0.0, 1.0)
		m.albedo_color.a = 0.9 * on
		r1.rotation.y = t * 2.5
		r1.scale = Vector3.ONE * (0.9 + 0.1 * sin(t * 10.0))
		if t > 0.4 and not golpeo:
			golpeo = true
			for i in 4:
				fx.glow(p + Vector3(0, 0.6 + i * 0.35 - 0.3, 0), Color(1, 0.55, 0.85, 0.85), 0.6 + i * 0.25, 0.45, 1.8, "fx_anillo")
			fx.burst(p + Vector3(0, 0.2, 0), {"tex": "fx_chispa", "n": 20, "ring": 0.7, "life": 0.7, "dir": Vector3.UP, "spread": 10.0, "v": Vector2(2, 3.5), "s": Vector2(0.08, 0.15), "grad": _g(MENTE)})
			fx.luz(p + Vector3(0, 0.6, 0), Color(1, 0.5, 0.85), 3.0, 3.5, 0.6)
			main.al_golpear_zona(src, dst, p, 1.1)
			main.ui.flash(Color(1, 0.7, 0.9), 0.12)
	fx._fin(r1)

# ---------------------------------------------------------------- 13. embestida: Carga Brutal
## El atacante toma impulso, corre hacia el rival dejando líneas de velocidad y lo arrolla.
func embestida(src: Actor, dst: Actor) -> void:
	var dx := dst.position.x - src.position.x
	var ini := src.slide
	var tw := main.create_tween()
	tw.tween_property(src, "slide", ini + Vector2(-signf(dx) * 12.0, 0), 0.18).set_ease(Tween.EASE_OUT)
	await main.wait(0.2)
	fx.polvo(src, 8)
	var lineas := fx.trail(fx, {"tex": "fx_glow", "n": 24, "life": 0.25, "v": Vector2(0, 0.1), "s": Vector2(0.06, 0.1), "grad": _g([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])})
	var t := 0.0
	var dur := 0.18
	var hasta := Vector2(dx - signf(dx) * 40.0, 0)
	while t < dur:
		t += await fx._frame()
		var k := clampf(t / dur, 0.0, 1.0)
		src.slide = ini.lerp(hasta, k * k)
		lineas.position = fx.cuerpo(src)
	lineas.emitting = false
	main.get_tree().create_timer(0.5).timeout.connect(lineas.queue_free)
	var c := fx.cuerpo(dst)
	main.hitstop(0.08)
	main.kick(0.7)
	main.al_golpear(src, dst)
	fx.golpe(c, Color(1, 1, 0.9), 1.4)
	fx.onda(fx.pies(dst), Color(1, 1, 1, 0.8), 0.3, 1.8, 0.35)
	var vuelta := main.create_tween()
	vuelta.tween_property(src, "slide", ini, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)

# ---------------------------------------------------------------- 14. escudo: Coraza
## Un escudo de piedra se arma alrededor del ánima: placas que giran y se cierran en una cúpula.
func escudo(a: Actor, dur := 1.4) -> void:
	var piv := Node3D.new()
	fx.add_child(piv)
	var placas: Array = []
	for i in 6:
		var b := fx._bill("fx_roca", Color(1, 1, 1, 1), 0.5, false, false)
		piv.add_child(b)
		placas.append(b)
	var domo := fx._bill("fx_burbuja", Color(1, 0.9, 0.7, 0.0), 1.9, false, false)
	piv.add_child(domo)
	fx.onda(fx.pies(a), Color(1, 0.85, 0.5, 0.8), 0.3, 1.6, 0.4)
	var t := 0.0
	while t < dur:
		t += await fx._frame()
		piv.position = fx.cuerpo(a, 16)
		var k := clampf(t / 0.35, 0.0, 1.0)
		for i in placas.size():
			var ang := float(i) / placas.size() * TAU + t * 3.0
			var rr := lerpf(1.6, 0.85, k)
			placas[i].position = Vector3(cos(ang) * rr, sin(ang * 2.0) * 0.15 + (1.0 - k) * -0.5, sin(ang) * rr * 0.6)
		(domo.material_override as StandardMaterial3D).albedo_color.a = 0.55 * k * clampf((dur - t) / 0.3, 0.0, 1.0)
	fx.burst(fx.cuerpo(a, 16), {"tex": "fx_roca", "add": false, "n": 8, "life": 0.6, "v": Vector2(1.5, 3), "g": Vector3(0, -9, 0), "s": Vector2(0.15, 0.25), "curve": fx.curva([Vector2(0, 1), Vector2(1, 1)]), "grad": _g([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])})
	fx._fin(piv)

# ---------------------------------------------------------------- 15. ola: Gran Ola
## Una ola sube detrás del atacante y avanza por el suelo hasta romper sobre el rival.
func ola(src: Actor, dst: Actor) -> void:
	var a := fx.pies(src)
	var b := fx.pies(dst)
	var bs := _base()
	var fwd := -bs.z
	var crestas: Array = []
	for i in 3:
		crestas.append(fx._cinta("fx_agua", true))
	var espuma := fx.trail(fx, {"tex": "fx_gota", "add": false, "n": 40, "life": 0.6, "r": 0.4, "dir": Vector3.UP, "spread": 40.0, "v": Vector2(1.5, 3.5), "g": Vector3(0, -9, 0), "s": Vector2(0.08, 0.15), "grad": _g([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])})
	var dur := 0.9
	var t := 0.0
	var dir := (b - a)
	dir.y = 0
	var lado := dir.cross(Vector3.UP).normalized()
	while t < dur:
		t += await fx._frame()
		var k := clampf(t / dur, 0.0, 1.0)
		var frente := a.lerp(b, k)
		var alto := sin(k * PI * 0.85) * 1.6 + 0.3
		for i in 3:
			var pts: Array = []
			var w: Array = []
			var u: Array = []
			for j in 12:
				var q := float(j) / 11.0 - 0.5
				pts.append(frente + lado * q * 3.2 + Vector3(0, alto * (1.0 - absf(q) * 0.8) * (1.0 - i * 0.25), 0) - dir.normalized() * i * 0.25)
				w.append(0.9 - i * 0.2)
				u.append(float(j) / 11.0 + t)
			crestas[i].trazar(pts, w, u, Color(0.6, 0.85, 1, (0.9 - i * 0.2) * clampf((dur - t) / 0.2 + 0.2, 0.0, 1.0)), fwd)
		espuma.position = frente + Vector3(0, alto, 0)
	espuma.emitting = false
	main.get_tree().create_timer(0.8).timeout.connect(espuma.queue_free)
	for c in crestas:
		fx._fin(c)
	main.al_golpear(src, dst)
	main.shake = 9.0
	fx.burst(fx.cuerpo(dst), {"tex": "fx_gota", "add": false, "n": 30, "life": 0.8, "r": 0.5, "v": Vector2(2, 5), "g": Vector3(0, -9, 0), "s": Vector2(0.1, 0.18), "grad": _g([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])})
	fx.onda(b, Color(0.5, 0.8, 1, 0.9), 0.4, 2.6, 0.6)

# ---------------------------------------------------------------- precalentado de lo nuevo
func precalentar(p: Vector3, piezas: Array) -> void:
	var nada := fx.grad([Color(1, 1, 1, 0.004), Color(1, 1, 1, 0.0)])
	for o in [{"tex": "fx_hoja", "add": false}, {"tex": "fx_roca", "add": false}]:
		var q: Dictionary = o.duplicate()
		q.merge({"n": 2, "life": 0.5, "v": Vector2(0, 0.1), "s": Vector2(0.2, 0.2), "grad": nada})
		fx.burst(p, q)
	var casi := Color(1, 1, 1, 0.004)
	var cb := _base()
	for k in 2:
		piezas.append(fx._bill("fx_hoja", casi, 0.3, false, true))
	for k in 6:
		piezas.append(fx._bill("fx_roca", casi, 0.3, false, false))
	piezas.append(fx._bill("fx_roca", casi, 0.3, false, true))
	piezas.append(fx._bill("fx_glow", casi, 0.3, false, true))
	piezas.append(fx._bill("fx_burbuja", casi, 0.3, false, false))
	for k in 12:
		piezas.append(fx._bill("fx_glow", casi, 0.3))
	for k in 7:
		piezas.append(fx._plano("fx_espiral", casi))
	piezas.append(fx._plano("fx_runa", casi))
	piezas.append(fx._plano("fx_glow", casi, false))
	piezas.append(fx._plano("fx_anillo", casi, false))
	for pz in piezas:
		if not pz.is_inside_tree():
			pz.position = p
			fx.add_child(pz)
	for k in 4:
		var c := fx._cinta("fx_rayo")
		c.trazar([p, p + cb.x * 0.3], [0.1, 0.1], [0.0, 1.0], casi, -cb.z)
		piezas.append(c)
	for k in 8:
		var c := fx._cinta("fx_tajo", false)
		c.trazar([p, p + cb.x * 0.3], [0.1, 0.1], [0.0, 1.0], casi, -cb.z)
		piezas.append(c)
	for k in 3:
		var c := fx._cinta("fx_agua")
		c.trazar([p, p + cb.x * 0.3], [0.1, 0.1], [0.0, 1.0], casi, -cb.z)
		piezas.append(c)

## ¿el ánima está dentro de la zona (en casillas, sobre el suelo)?
func _dentro(a: Actor, c: Vector3, r: float) -> bool:
	var q := fx.pies(a)
	return Vector2(q.x - c.x, q.z - c.z).length() <= r
