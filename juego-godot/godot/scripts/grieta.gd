class_name Grieta
## Grietas Ánima (js/dungeon.js): mazmorras que cambian cada vez que entras. Tres pisos de cueva
## hechos al azar (autómata celular) con hierba, charcos, rocas y cofres en los callejones; en el
## fondo duerme un alfa colosal que suelta un botín extraordinario y abre un portal de salida.
## generar() devuelve un mapa con el mismo formato que datos/mapas/*.json.

const W := 42
const H := 32
static var TEMAS: Dictionary = Jugar._js("dng_themes")
const LEGENDARIOS := ["silvaneo", "auroros", "marealis", "albora"]
const LIBRES := ".,c%fΩΘ"

## generador pseudoaleatorio con semilla (como mulberry32 del juego: misma semilla, misma grieta)
class Azar:
	var r := RandomNumberGenerator.new()
	func _init(s: int) -> void:
		r.seed = s
	func f() -> float:
		return r.randf()
	func i(n: int) -> int:
		return int(r.randf() * n)

static func _tallar(az: Azar) -> Dictionary:
	var g: Array = []
	for y in H:
		var fila: Array = []
		for x in W:
			fila.append(1 if x < 2 or y < 2 or x >= W - 2 or y >= H - 2 else (1 if az.f() < 0.44 else 0))
		g.append(fila)
	for it in 5:
		var n: Array = []
		for y in H:
			n.append(g[y].duplicate())
		for y in range(2, H - 2):
			for x in range(2, W - 2):
				var c := 0
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						c += g[y + dy][x + dx]
				n[y][x] = 1 if c >= 5 else 0
		g = n
	for y in range(2, H - 2):
		for x in range(2, W - 2):
			if g[y][x] == 1 and g[y - 1][x] == 0 and g[y + 1][x] == 0:
				g[y][x] = 0
	# la región conectada más grande
	var visto := PackedInt32Array()
	visto.resize(W * H)
	visto.fill(-1)
	var mejor := -1
	var mejor_n := 0
	var id := 0
	for y in H:
		for x in W:
			if g[y][x] == 1 or visto[y * W + x] >= 0:
				continue
			var n := 0
			var q := [Vector2i(x, y)]
			visto[y * W + x] = id
			while not q.is_empty():
				var p: Vector2i = q.pop_back()
				n += 1
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var v: Vector2i = p + d
					if g[v.y][v.x] == 0 and visto[v.y * W + v.x] < 0:
						visto[v.y * W + v.x] = id
						q.append(v)
			if n > mejor_n:
				mejor_n = n
				mejor = id
			id += 1
	for y in H:
		for x in W:
			if g[y][x] == 0 and visto[y * W + x] != mejor:
				g[y][x] = 1
	return {"g": g, "n": mejor_n}

static func _bfs(g: Array, s: Vector2i) -> PackedInt32Array:
	var d := PackedInt32Array()
	d.resize(W * H)
	d.fill(-1)
	d[s.y * W + s.x] = 0
	var q := [s]
	var i := 0
	while i < q.size():
		var p: Vector2i = q[i]
		i += 1
		for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var v: Vector2i = p + dd
			if v.x < 0 or v.y < 0 or v.x >= W or v.y >= H or g[v.y][v.x] != 0 or d[v.y * W + v.x] >= 0:
				continue
			d[v.y * W + v.x] = d[p.y * W + p.x] + 1
			q.append(v)
	return d

static func _especies(tema: Dictionary, semilla: int, etapa3: bool) -> Array:
	var az := Azar.new(semilla * 13 + 5)
	var lista: Array = []
	for s in Jugar._js_especies():
		if s.key in LEGENDARIOS or not Jugar.ANIMA.has(s.key):
			continue
		var ok := int(s.stage) == 3 if etapa3 else int(s.stage) <= 2
		if not ok:
			continue
		for t in s.types:
			if t in tema.types:
				lista.append(s.key)
				break
	if etapa3:
		return [lista[az.i(lista.size())]] if not lista.is_empty() else ["eclipsor"]
	var out: Array = []
	while out.size() < 6 and not lista.is_empty():
		out.append(lista.pop_at(az.i(lista.size())))
	return out

static func _cofres(nivel: int) -> Array:
	var p := [["superpocion", 2], ["hiperpocion", 1], ["revivir", 1], ["superesfera", 3], ["esfera_rapida", 2], ["esfera_nocturna", 2], ["baya_dulce", 3], ["mineral", 4], ["cuerda", 1]]
	if nivel >= 25:
		p.append_array([["ultraesfera", 3], ["hiperpocion", 2], ["caramelo", 1]])
	return p

## botín del alfa colosal
static func tesoro() -> Array:
	var r := Botin.rng
	var out := [["caramelo", 2], [["colmillo_alfa", "escudo_alfa", "corona_alfa"][r.randi() % 3], 1]]
	var pool := [["ultraesfera", 5], ["hiperpocion", 3], ["revivir", 2], ["piedra_sinergia", 1], ["lente_foco", 1], ["nucleo_mente", 1], ["nucleo_hierro", 1], ["esfera_rapida", 5], ["caramelo", 2]]
	for i in 2:
		out.append(pool.pop_at(r.randi() % pool.size()))
	if r.randf() < 0.08:
		out.append(["maestra", 1])
	return out

static func generar(tema_k: String, piso: int, semilla: int, nivel: int) -> Dictionary:
	var T: Dictionary = TEMAS[tema_k]
	var az := Azar.new(semilla)
	var cv := {}
	for k in 20:
		cv = _tallar(az)
		if int(cv.n) > 380:
			break
	var g: Array = cv.g
	var celdas: Array = []
	for y in range(2, H - 2):
		for x in range(2, W - 2):
			if g[y][x] == 0:
				celdas.append(Vector2i(x, y))
	var ini: Vector2i = celdas[az.i(celdas.size())]
	var d := _bfs(g, ini)
	var lejos := ini
	var fd := 0
	for c in celdas:
		if d[c.y * W + c.x] > fd:
			fd = d[c.y * W + c.x]
			lejos = c
	var jefe := piso >= 3
	if jefe:   # sala del jefe: un óvalo abierto alrededor del punto más lejano
		for y in range(-6, 7):   # tan ancha como la arena del combate
			for x in range(-8, 9):
				var X := lejos.x + x
				var Y := lejos.y + y
				if X > 1 and Y > 1 and X < W - 2 and Y < H - 2 and (x * x) / 64.0 + (y * y) / 36.0 <= 1.0:
					g[Y][X] = 0
	var rows: Array = []
	for y in H:
		var fila: Array = []
		for x in W:
			fila.append(T.wall if g[y][x] == 1 else T.floor)
		rows.append(fila)
	var nz := Azar.new(semilla * 7 + 3)
	var libre := func(x: int, y: int) -> bool: return rows[y][x] == T.floor
	var cerca := func(x: int, y: int, rad: int) -> bool:
		return absi(x - ini.x) + absi(y - ini.y) < rad or absi(x - lejos.x) + absi(y - lejos.y) < (8 if jefe else rad)
	var mancha := func(cx: int, cy: int, rad: int, ch: String, evitar: int) -> void:
		for y in range(-rad, rad + 1):
			for x in range(-rad, rad + 1):
				var X := cx + x
				var Y := cy + y
				if X < 2 or Y < 2 or X >= W - 2 or Y >= H - 2:
					continue
				if x * x + y * y <= rad * rad + nz.f() * 2.0 and libre.call(X, Y) and not cerca.call(X, Y, evitar):
					rows[Y][X] = ch
	if T.get("grass") != null:
		for i in 7:
			var c: Vector2i = celdas[nz.i(celdas.size())]
			mancha.call(c.x, c.y, 2 + nz.i(2), T.grass, 3)
	for i in 3:   # charcos (o lava) que no cortan el camino al final
		var c: Vector2i = celdas[nz.i(celdas.size())]
		var antes: Array = []
		for f in rows:
			antes.append(f.duplicate())
		mancha.call(c.x, c.y, 1 + nz.i(2), T.pool, 4)
		var gg: Array = []
		for f in rows:
			var fg: Array = []
			for ch in f:
				fg.append(0 if LIBRES.contains(ch) else 1)
			gg.append(fg)
		if _bfs(gg, ini)[lejos.y * W + lejos.x] < 0:
			rows = antes
	for i in 18:   # rocas y flores que no bloquean
		var c: Vector2i = celdas[nz.i(celdas.size())]
		if not libre.call(c.x, c.y) or cerca.call(c.x, c.y, 3):
			continue
		var ch: String = T.deco[nz.i(T.deco.size())]
		if ch != "f":
			var abiertas := 0
			for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if libre.call(c.x + dd.x, c.y + dd.y):
					abiertas += 1
			if abiertas < 4:
				continue
		rows[c.y][c.x] = ch
	# cofres en los callejones sin salida
	var objetos: Array = []
	var sin_salida: Array = []
	for c in celdas:
		if not libre.call(c.x, c.y) or cerca.call(c.x, c.y, 3):
			continue
		var muros := 0
		for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if rows[c.y + dd.y][c.x + dd.x] == T.wall:
				muros += 1
		if muros >= 3:
			sin_salida.append(c)
	var pool: Array = [] if jefe else _cofres(nivel)
	for i in 3 + nz.i(2):
		if sin_salida.is_empty() or pool.is_empty():
			break
		var c: Vector2i = sin_salida.pop_at(nz.i(sin_salida.size()))
		var it: Array = pool[nz.i(pool.size())]
		objetos.append({"x": c.x + 0.5, "y": c.y + 0.7, "item": it[0], "n": it[1], "flag": "dng_%d_%d_%d" % [semilla, piso, i], "cofre": true})
	var disparadores: Array = []
	var gente: Array = []
	var deco: Array = []
	if not jefe:
		rows[lejos.y][lejos.x] = "Ω"
		disparadores.append({"x": lejos.x, "y": lejos.y, "w": 1, "h": 1, "script": "dng_next"})
		deco.append({"k": "grieta", "x": lejos.x + 0.5, "y": lejos.y + 0.5, "color": "#5aa8ff"})
	else:
		var sp: String = _especies(T, semilla, true)[0]
		gente.append({"id": "dng_boss", "look": sp, "anima": true, "x": lejos.x + 0.5, "y": lejos.y + 0.7, "vista": "frente",
			"nombre": Jugar.ANIMA.get(sp, [sp])[0] + " alfa", "guion": "dng_boss", "radio": 1.2, "criatura": [sp, nivel + 6], "oculto_si": "dng_boss_%d" % semilla})
	var L0 := nivel + 1 + piso
	var salvajes: Array = []
	var esp := _especies(T, semilla + piso, false)
	for i in esp.size():
		salvajes.append([esp[i], L0, L0 + 3, 10 + i * 3])
	# muros, árboles y decorado en 3D
	var bloques: Array = []
	var pasto: Array = []
	for y in H:
		var x := 0
		while x < W:
			var ch: String = rows[y][x]
			if ch == "C" or ch == "W":
				var bajo: bool = y > 0 and rows[y - 1][x] != ch
				var x1 := x
				while x1 < W and rows[y][x1] == ch and (y > 0 and rows[y - 1][x1] != ch) == bajo:
					x1 += 1
				var alto := (0.45 if bajo else 1.7) if ch == "C" else (0.5 if bajo else 1.25)
				bloques.append([x, y, x1, y + 1, 0.0, alto, "piedra", "#7a6e62" if ch == "C" else "#9a6a52"])
				x = x1
				continue
			if ch == ",":
				var x1 := x
				while x1 < W and rows[y][x1] == ",":
					x1 += 1
				pasto.append([x, y, x1 - x, 1])
				x = x1
				continue
			match ch:
				"T":
					var borde := false   # solo los árboles que se ven (junto al suelo); el resto, tapado
					for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(0, 2)]:
						var X: int = x + dd.x
						var Y: int = y + dd.y
						if X >= 0 and Y >= 0 and X < W and Y < H and rows[Y][X] != "T":
							borde = true
					# los del borde sur de un claro taparían al jugador: ahí van arbustos bajos
					if y > 0 and rows[y - 1][x] != "T":
						deco.append({"k": "arbusto", "x": x + 0.5, "y": y + 0.6, "solid": false})
					elif borde or (x + y) % 3 == 0:
						deco.append({"k": ["arbol1", "arbol2", "pino1", "arbol3"][(x * 7 + y * 3) % 4], "x": x + 0.5, "y": y + 0.8, "solid": false})
				"R", "o", "®":
					deco.append({"k": "roca", "x": x + 0.5, "y": y + 0.6, "tint": {"R": "#8a7e72", "o": "#6a5e62", "®": "#4a3a36"}[ch]})
				"f":
					deco.append({"k": "flores", "x": x + 0.5, "y": y + 0.6})
			x += 1
	var filas: Array = []
	for f in rows:
		filas.append("".join(f))
	return {"id": "dng", "nombre": "%s · Piso %d%s" % [T.name, piso, " (fondo)" if jefe else ""], "rows": filas, "w": W, "h": H,
		"tipo": "cueva" if T.get("cave", false) else "exterior", "cueva": T.get("cave", false), "interior": false, "cerrado": T.get("volcanic", false),
		"oscuro": float(T.get("dark", 0.0)), "libres": LIBRES, "suelo": "dng_" + tema_k, "musica": "combate" if jefe else "pueblo",
		"buildings": [], "deco": deco, "bloques": bloques, "pasto": pasto, "salvajes": salvajes, "tasa": 0.16,
		"salidas": [], "carteles": [], "objetos": objetos, "gente": gente, "disparadores": disparadores,
		"inicio": [ini.x + 0.5, ini.y + 0.7, "frente"], "grieta": true, "lejos": [lejos.x + 0.5, lejos.y + 0.7]}

## el suelo pintado de la grieta (16 px por casilla, con ruido y tramado, como los mapas del juego)
static func suelo(L: Dictionary) -> ImageTexture:
	var pal := {".": ["#5a9a44", "#529040", "#66a64e"], ",": ["#4a8a38", "#427e32", "#56963e"], "c": ["#544a40", "#4c4238", "#5e5448"],
		"%": ["#5a524e", "#524a46", "#665c56"], "~": ["#3a6ea0", "#34649a", "#5a8ec0"], "w": ["#224a78", "#1e426c", "#3a6496"],
		"A": ["#f07a20", "#e0601c", "#ffb040"], "Ω": ["#3a3a5a", "#32324e", "#4a4a6a"], "Θ": ["#e0c880", "#d0b870", "#f0e0a0"]}
	var tp := 16
	var img := Image.create(int(L.w) * tp, int(L.h) * tp, false, Image.FORMAT_RGB8)
	var base := "c" if L.cueva else ("%" if String(L.suelo).ends_with("volcan") else ".")
	var rn := RandomNumberGenerator.new()
	rn.seed = 5
	var agua := "~wA"
	for y in int(L.h):
		var fila: String = L.rows[y]
		for x in int(L.w):
			var ch := fila[x]
			var cs: Array = pal.get(ch, pal[base])
			var tono := rn.randf_range(-0.035, 0.035)   # cada casilla, un tono apenas distinto
			var c0: Color = Color(cs[0]).lightened(tono) if tono > 0 else Color(cs[0]).darkened(-tono)
			var orilla: bool = agua.contains(ch) and y > 0 and not agua.contains(String(L.rows[y - 1])[x])
			for py in tp:
				for px in tp:
					var r := rn.randf()
					var c := c0
					if r < 0.07:
						c = Color(cs[2])
					elif r < 0.22:
						c = Color(cs[1])
					if orilla and py < 2:   # borde claro arriba del agua y la lava
						c = Color(cs[2]).lightened(0.2)
					img.set_pixel(x * tp + px, y * tp + py, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
