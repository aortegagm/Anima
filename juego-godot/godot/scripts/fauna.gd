class_name Fauna
extends RefCounted
## Ánimas salvajes que se ven en la hierba alta (como js/wildlife.js): pasean, comen cebos, huyen si
## te ven (las tímidas) o te persiguen (las bravas); las de manada avisan a las demás; de noche
## algunas esperan escondidas (solo se les ven los ojos) y saltan si pasas cerca. Si una te toca,
## empieza el combate. Con Sigilo te detectan mucho menos, y si le lanzas una esfera sin que te haya
## visto, la capturas por sorpresa.

var j   # jugar.gd
var m   # main.gd
var lista: Array = []    # cada una: {a, k, nv, alfa, x (px), est, ...}
var cebos: Array = []    # {p (px), t, nodo}
var spots: Array = []    # casillas de hierba alta (Vector2i)
var maximo := 0
var timer := 4.0
var _pool: Array = []    # actores ya creados que se pueden volver a usar (no se borran: el mundo 3D los recuerda)
var rng := RandomNumberGenerator.new()
var _manadas := 0

const T := Vector2(32, 20)

func _init(jugar) -> void:
	j = jugar
	m = jugar.m
	rng.randomize()

## al entrar al mapa
func armar() -> void:
	Menu._cargar()   # los datos de las especies (tipos, etapa) se leen al abrir el menú: aquí hacen falta antes
	lista = []
	cebos = []
	spots = []
	timer = 4.0
	if OS.get_environment("SIN_FAUNA") != "" or m.L.get("cueva", false) or m.L.get("interior", false) or m.L.get("grieta", false) or m.L.get("salvajes", []).is_empty():
		return
	for y in m.L.rows.size():
		var row: String = m.L.rows[y]
		for x in row.length():
			if row[x] == ",":
				spots.append(Vector2i(x, y))
	maximo = mini(6, maxi(2, spots.size() / 18))
	if spots.is_empty():
		maximo = 0
	for i in maximo:
		if lista.size() < maximo:
			_aparecer(true)

func hay() -> bool:
	return maximo > 0

static func es_manada(k: String) -> bool:
	var e: Dictionary = Menu.ESP.get(k, {})
	var tp: Array = e.get("tipos", [])
	return int(e.get("stage", 1)) == 1 and ("normal" in tp or "bicho" in tp)

static func es_emboscador(k: String) -> bool:
	var tp: Array = Menu.ESP.get(k, {}).get("tipos", [])
	return "sombra" in tp or "mente" in tp

func _elegir() -> Array:
	var pool: Array = j.salvajes_ahora()
	if pool.is_empty():
		return []
	var lluvia := Reloj.es_lluvia(Reloj.clima_en(m.L))
	var total := 0.0
	var pesos: Array = []
	for s in pool:
		var w := float(s[3])
		var tp: Array = Menu.ESP.get(s[0], {}).get("tipos", [])
		if lluvia:
			if "agua" in tp or "electrico" in tp:
				w *= 3.0
			if "fuego" in tp:
				w *= 0.3
		pesos.append(w)
		total += w
	var r := rng.randf() * total
	for i in pool.size():
		r -= pesos[i]
		if r <= 0.0:
			return pool[i]
	return pool[0]

func _actor(k: String) -> Actor:
	for a in _pool:
		if a.key == k and not a.visible:
			_pool.erase(a)
			return a
	var a: Actor = m.actor("fauna_%d" % m.A.size(), "animas", k, Vector2.ZERO, "lado")
	return a

func _aparecer(inicial: bool) -> void:
	if spots.is_empty():
		return
	var pj: Vector2 = j.P.position / T
	for intento in 12:
		var c: Vector2i = spots[rng.randi() % spots.size()]
		if absf(c.x - pj.x) + absf(c.y - pj.y) < (5.0 if inicial else 9.0):
			continue
		var e := _elegir()
		if e.is_empty():
			return
		var k: String = e[0]
		var noche := not Reloj.de_dia()
		var n := mini(maximo + 2 - lista.size(), rng.randi_range(2, 3)) if es_manada(k) else 1
		_manadas += 1
		var manada: int = _manadas if n > 1 else 0
		for i in maxi(1, n):
			var off := Vector2(rng.randf_range(-1.1, 1.1), rng.randf_range(-0.6, 0.6)) if i > 0 else Vector2.ZERO
			var p := Vector2(c.x + 0.5, c.y + 0.6) + off
			if i > 0 and not _pisable(p):
				continue
			var alfa := i == 0 and rng.randf() < 0.06
			var nv := mini(100, int(e[2]) + 6) if alfa else rng.randi_range(int(e[1]), int(e[2]))
			var tp: Array = Menu.ESP.get(k, {}).get("tipos", [])
			var brava := alfa or (rng.randf() < (0.75 if ("sombra" in tp or "roca" in tp or "fuego" in tp) else 0.4))
			var a := _actor(k)
			a.at(p)
			a.visible = true
			a.faded = false
			a.appear = 0.0
			a.px_scale = 0.9 if alfa else 0.72   # en el mapa, algo más chicas que en combate: si no, tapan al jugador
			a.aura = Color(1.0, 0.12, 0.25, 0.8) if alfa else Color(0, 0, 0, 0)
			a.play("reposo")
			a.view = "lado" if rng.randf() < 0.5 else "izq"
			m.create_tween().tween_property(a, "appear", 1.0, 0.6)
			var emb: bool = noche and es_emboscador(k) and not alfa
			if emb:
				a.visible = false
			lista.append({"a": a, "k": k, "nv": nv, "alfa": alfa, "casa": p, "meta": p, "wait": rng.randf_range(0, 2),
				"est": "pasea", "brava": brava, "alerta": 0.0, "manada": manada, "emboscada": emb, "cebo": null,
				"comer": 0.0, "ojos": null, "t0": 1.0 if inicial else 0.0})
		return

## casilla pisable para una criatura: hierba, camino y flores (no agua, muros ni árboles)
func _pisable(p: Vector2) -> bool:
	var x := int(floor(p.x))
	var y := int(floor(p.y))
	if y < 0 or y >= m.L.rows.size() or x < 0 or x >= String(m.L.rows[y]).length():
		return false
	var ch := String(m.L.rows[y])[x]
	var libres: String = m.L.get("libres", ".:f") + ","
	if not libres.contains(ch) or ch == "~" or ch == "=":
		return false
	for o in m._obst:
		if p.x > o[1] and p.x < o[3] and p.y > o[2] and p.y < o[4]:
			return false
	return true

func _sentido(c: Dictionary) -> float:
	var r := 3.75 if c.brava else 2.5
	if c.alfa:
		r = 5.0
	if j.sigilo:
		r *= 0.3 if j._en_pasto(j.P.position / T) else 0.5
	if c.est == "come":
		r *= 0.5
	return r

func _avisar_manada(c: Dictionary, pj: Vector2) -> void:
	if c.manada == 0:
		return
	for o in lista:
		if o != c and o.manada == c.manada and (o.est == "pasea" or o.est == "come"):
			if o.brava:
				o.est = "alerta"
				o.alerta = 0.8
				o.a.show_emote("!", 1.0)
			else:
				o.est = "huye"
				var d: Vector2 = (o.a.position / T - pj).normalized()
				o.meta = o.a.position / T + d * 2.7

## cada cuadro en el mapa (no corre durante diálogos ni combates)
func tick(dt: float) -> void:
	if maximo <= 0 or j.P == null:
		return
	timer -= dt
	if timer <= 0.0:
		timer = rng.randf_range(8.0, 15.0)
		if lista.size() < maximo:
			_aparecer(false)
	for b in cebos:
		b.t -= dt
		if b.t <= 0.0 and is_instance_valid(b.nodo):
			m.fx3._fin(b.nodo)
	cebos = cebos.filter(func(b): return b.t > 0.0)
	var pj: Vector2 = j.P.position / T
	var repele: bool = j.repelente_pasos > 0
	var apuntando: bool = j.apuntando_campo()
	for c in lista.duplicate():
		if c.get("atrapada", false):
			continue
		var a: Actor = c.a
		c.t0 = minf(1.0, c.t0 + dt * 1.5)
		var yo: Vector2 = a.position / T
		var d := (yo - pj) * Vector2(1, 1.25)
		var dist := d.length()
		var debil: bool = repele and c.nv < j.nivel_yo and not c.alfa
		# te tocó: ¡combate!
		if dist < 0.8 and c.t0 >= 1.0 and not apuntando and not c.emboscada:
			_pelear(c)
			return
		# emboscada nocturna: quieta y escondida hasta que pasas cerca
		if c.emboscada:
			_ojos(c, true)
			if not debil and dist < (1.1 if j.sigilo else 2.1):
				c.emboscada = false
				_ojos(c, false)
				a.visible = true
				a.appear = 1.0
				c.est = "carga"
				a.show_emote("!", 1.0)
				m.sfx("reto", -8.0)
			continue
		if c.est == "pasea" or c.est == "come":
			var r := _sentido(c)
			if c.brava and not debil and dist < r:
				c.est = "alerta"
				c.alerta = 0.4 if c.alfa else 0.6
				a.show_emote("!", 1.0)
				m.sfx("blip", -6.0)
				_avisar_manada(c, pj)
			elif not c.brava and dist < r:
				c.est = "huye"
				c.meta = yo + (yo - pj).normalized() * 2.5
				_avisar_manada(c, pj)
		match c.est:
			"alerta":
				c.alerta -= dt
				a.face_to(j.P.position)
				a.play("reposo")
				if c.alerta <= 0.0:
					c.est = "carga"
				continue
			"carga":
				if dist > 7.0:
					c.est = "pasea"
					continue
				var v := (pj - yo).normalized() * (5.5 if c.alfa else 4.9) * dt
				if _pisable(yo + v):
					a.position += v * T
				_andar(a, v)
				continue
			"huye":
				if dist > 4.4:
					c.est = "pasea"
			"come":
				c.comer -= dt
				a.hop = absf(sin(Time.get_ticks_msec() * 0.01)) * 2.0
				if Engine.get_process_frames() % 50 == 0:
					a.show_emote("♥", 0.6)
				if c.comer <= 0.0 or not cebos.has(c.cebo):
					if c.comer <= 0.0 and c.cebo != null:
						c.cebo.t = 0.0
					c.est = "pasea"
					c.cebo = null
					c.wait = 1.0
					a.hop = 0.0
				continue
		# cebos: se acercan a comer
		if c.est == "pasea":
			for b in cebos:
				if (b.p / T - yo).length() < 5.6:
					c.cebo = b
					c.meta = b.p / T + Vector2(-0.4 if yo.x < b.p.x / T.x else 0.4, 0)
					if (c.meta - yo).length() < 0.2:
						c.est = "come"
						c.comer = 5.0
					break
		if c.wait > 0.0 and c.cebo == null:
			c.wait -= dt
			if a.action != "reposo":
				a.play("reposo")
			continue
		var dd: Vector2 = c.meta - yo
		var vel := 3.75 if c.est == "huye" else (1.9 if c.cebo != null else 1.25)
		if dd.length() < 0.06:
			if c.cebo != null:
				continue
			c.wait = rng.randf_range(1.0, 3.5)
			for i in 6:
				var q: Vector2 = c.casa + Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-1.6, 1.6))
				if _pisable(q):
					c.meta = q
					break
			continue
		var paso: Vector2 = dd.normalized() * minf(dd.length(), vel * dt)
		if _pisable(yo + paso):
			a.position += paso * T
			_andar(a, paso)
		else:
			c.meta = yo
			if c.cebo != null:
				c.cebo = null
				c.wait = 2.0

func _andar(a: Actor, v: Vector2) -> void:
	if v.length() < 0.0001:
		return
	if absf(v.x) > absf(v.y) * 0.8:
		a.view = "lado" if v.x > 0 else "izq"
	else:
		a.view = "frente" if v.y > 0 else "espalda"
	if a.action != "caminar":
		a.play("caminar", false, 9.0)

## ojos amarillos que parpadean en la oscuridad (el emboscador escondido)
func _ojos(c: Dictionary, si: bool) -> void:
	if si:
		if c.ojos == null:
			var o = m.fx3._bill("fx_glow", Color(1.0, 0.9, 0.3, 1), 0.18)
			var o2 = m.fx3._bill("fx_glow", Color(1.0, 0.9, 0.3, 1), 0.18)
			m.fx3.add_child(o)
			m.fx3.add_child(o2)
			c.ojos = [o, o2]
		var base: Vector3 = m.mundo.to3(c.a.position, 14.0)
		var on := int(Time.get_ticks_msec() / 770.0 + c.casa.x) % 4 != 0
		c.ojos[0].position = base + Vector3(-0.12, 0, 0)
		c.ojos[1].position = base + Vector3(0.12, 0, 0)
		c.ojos[0].visible = on
		c.ojos[1].visible = on
	elif c.ojos != null:
		m.fx3._fin(c.ojos[0])
		m.fx3._fin(c.ojos[1])
		c.ojos = null

## durante un combate no se ven (podrían quedar dentro de la arena)
func ocultar() -> void:
	for c in lista:
		c.a.visible = false
		_ojos(c, false)

## al volver al mapa: las que quedaron muy cerca se van (si no, empezaría otro combate al tiro)
func mostrar() -> void:
	var pj: Vector2 = j.P.position / T
	for c in lista.duplicate():
		if ((c.a.position / T - pj) * Vector2(1, 1.25)).length() < 3.0:
			quitar(c)
			continue
		c.a.visible = not c.emboscada
		c.a.appear = 1.0
		c.t0 = 0.0
		if c.est == "carga" or c.est == "alerta":
			c.est = "pasea"
	timer = maxf(timer, 6.0)

func quitar(c: Dictionary) -> void:
	_ojos(c, false)
	lista.erase(c)
	c.a.visible = false
	c.a.hop = 0.0
	c.a.aura = Color(0, 0, 0, 0)
	_pool.append(c.a)

func _pelear(c: Dictionary) -> void:
	var p: Vector2 = c.a.position
	quitar(c)
	j.salvaje_desde(c.k, c.nv, c.alfa, p)

## empieza un combate: las demás se asustan y huyen lejos de la zona, y se esconden en la hierba
func dispersar(centro_t: Vector2) -> void:
	for c in lista:
		_ojos(c, false)
		var a: Actor = c.a
		if not a.visible:
			continue
		var d: Vector2 = a.position / T - centro_t
		var dir := d.normalized() if d.length() > 0.1 else Vector2(1, 0)
		a.show_emote("!", 0.6)
		var meta := a.position + dir * T * 3.5
		_andar(a, dir)
		var tw: Tween = m.create_tween()
		tw.tween_interval(0.25)
		tw.tween_property(a, "position", meta, 0.9).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(a, "appear", 0.0, 0.5).set_delay(0.6)
		tw.tween_callback(func():
			a.visible = false
			a.appear = 1.0)

## la criatura más cercana a un punto (px), si hay una a menos de r casillas
func en(p_px: Vector2, r: float) -> Dictionary:   # r: radio en casillas
	var mejor := {}
	var md := r
	for c in lista:
		if c.emboscada or c.get("atrapada", false):
			continue
		var d: float = ((c.a.position - p_px) / T).length()
		if d < md:
			md = d
			mejor = c
	return mejor

func cercana(p_px: Vector2, r: float) -> Dictionary:
	return en(p_px, r)

func poner_cebo(p_px: Vector2) -> void:
	var n = m.fx3._bill("fx_glow", Color(1.0, 0.45, 0.65, 1), 0.3)
	m.fx3.add_child(n)
	n.position = m.mundo.to3(p_px, 4.0)
	cebos.append({"p": p_px, "t": 20.0, "nodo": n})

## ¿alerta? (ya te vio: una esfera rebota)
static func sin_ver(c: Dictionary) -> bool:
	return c.est == "pasea" or c.est == "come"
