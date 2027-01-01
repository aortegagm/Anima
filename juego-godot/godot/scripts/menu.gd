class_name Menu
extends Control
## Menús de la parte jugable, copiados del juego en JavaScript (js/polish.js, js/bag2.js, js/ui.js):
## - Pausa: la lista con íconos a la derecha, con el lugar, el dinero y el objetivo abajo a la izquierda.
## - Ánimas: la vitrina con el ánima elegida grande y la lista del equipo a la derecha.
## - Ficha: pestañas Datos, Ataques y Evolución.
## - Mochila: fondo de cuero, la mochila dibujada, bolsillos con pestañas, lista y descripción.
## - Ficha de entrenador.
## Todo se dibuja en la misma cuadrícula del juego (426 × 240 puntos) agrandada 4,5 veces, con la
## misma letra pixelada (arte/menu/fuente.png, sacada de js/core.js).

signal cerrado

const S := 4.5                       # 240 puntos del juego -> 1080 píxeles
var j                                # jugar.gd
var pant := "pausa"                  # pausa, equipo, ficha, mochila, tarjeta
var _sel := 0                        # ánima elegida (vitrina y ficha)
var _pag := 0                        # página de la ficha
var _bolsillo := 0
var _obj := 0                        # fila elegida en la mochila
var _ip := 0                         # fila elegida en la pausa
var _t := 0.0
var _ox := 0.0                       # desplazamiento (pantallas de 320 de ancho van centradas)
var _zonas: Array = []               # [Rect2 en puntos, Callable]
var _popup: Array = []               # ventanita de opciones: [[texto, Callable], ...]
var _popup_pos := Vector2.ZERO
var _popup_tit := ""
var _aviso := ""
var _aviso_t := 0.0
var _const: Constelacion = null
var _mov := 0                        # ataque elegido en la ficha (página Ataques)

static var _fuente: Texture2D
static var _glifos := {}
static var _tex := {}
static var _cuero: Texture2D
static var _puntos: Texture2D        # fondo de la vitrina (antes ~1600 rectángulos por cuadro)
static var _cuadros := {}            # mosaicos de fondo (uno por par de colores)
static var ESP := {}                 # datos de las especies (número, estadísticas, descripción, evolución)

const TIPOS := {"normal": ["Normal", "NOR"], "fuego": ["Fuego", "FUE"], "agua": ["Agua", "AGU"], "planta": ["Planta", "PLA"],
	"electrico": ["Eléctrico", "ELE"], "roca": ["Roca", "ROC"], "viento": ["Viento", "VIE"], "bicho": ["Bicho", "BIC"],
	"sombra": ["Sombra", "SOM"], "mente": ["Mente", "MEN"]}
const FORMA := {"cerca": "Cuerpo", "dist": "Proyectil", "zona": "Zona", "propio": "Apoyo"}
const FORMA_TXT := {"cerca": "Golpe cuerpo a cuerpo: hay que acercarse.", "dist": "Se lanza desde lejos hacia el rival.",
	"zona": "Marca el suelo y luego estalla: el rival puede salir de la marca.", "propio": "Se usa sobre sí mismo."}
## objetos: sacados del juego (datos/js/items.json) -> [nombre, descripción, PS que cura, precio, ícono, color, datos]
static var _objs := {}
const ICONO := {"potion": "it_pocion", "berry": "it_baya", "revive": "it_revivir", "spray": "it_repelente", "rope": "it_cuerda",
	"candy": "it_caramelo", "core": "it_nucleo", "charm": "it_amuleto", "key": "it_pase"}
const ESF_ICONO := {"esfera": "esf_esfera", "super": "esf_super", "ultra": "esf_ultra", "master": "esf_master", "pesada": "esf_pesada",
	"rapida": "esf_rapida", "nocturna": "esf_nocturna", "red": "esf_red"}
static func obj(k: String) -> Array:
	if _objs.is_empty():
		var it: Dictionary = Jugar._js("items")
		for id in it:
			var d: Dictionary = it[id]
			var ic: String = ESF_ICONO.get(d.get("sphere", ""), "") if d.has("sphere") else ICONO.get(d.get("icon", ""), "it_pase")
			_objs[id] = [d.name, d.get("desc", ""), int(d.get("heal", 0)), int(d.get("price", 0)), ic, d.get("color", ""), d]
	return _objs.get(k, [k, "", 0, 0, "it_pase", "", {}])

## bolsillo de cada objeto: 0 curación, 1 esferas, 2 amuletos, 3 objetos, 4 clave
static func bolsillo(k: String) -> int:
	var d: Dictionary = obj(k)[6]
	if d.has("heal") or d.has("revive"):
		return 0
	if d.has("sphere"):
		return 1
	if d.has("held"):
		return 2
	if d.has("key"):
		return 4
	return 3

## se puede usar desde la mochila sobre un ánima
static func usable(k: String) -> bool:
	var d: Dictionary = obj(k)[6]
	return d.has("heal") or d.has("revive") or d.has("rare") and k == "caramelo" or d.has("evoItem") or d.has("resetTalents") or d.has("held")

const BOLSILLOS := [
	["Curación", "it_pocion", "#d85868"],
	["Esferas", "esf_esfera", "#4a88d8"],
	["Amuletos", "it_amuleto", "#9a5ad0"],
	["Objetos", "it_cuerda", "#4a9a58"],
	["Clave", "it_pase", "#d8a030"],
]

# ================================================================ abrir y cerrar
func abrir(jugar) -> void:
	j = jugar
	_cargar()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	position = Vector2.ZERO
	set_deferred("size", get_viewport().get_visible_rect().size)   # su padre es una capa (no un Control): sin esto mide 0 y no recibe toques
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	j.guardar_lider()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.12)

static func _cargar() -> void:
	if _fuente:
		return
	_fuente = load("res://arte/menu/fuente.png")
	_glifos = JSON.parse_string(FileAccess.get_file_as_string("res://arte/menu/fuente.json"))
	ESP = JSON.parse_string(FileAccess.get_file_as_string("res://datos/especies.json"))

func _process(dt: float) -> void:
	_t += dt
	_aviso_t = maxf(0.0, _aviso_t - dt)
	queue_redraw()

func _cerrar() -> void:
	set_process_input(false)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.1)
	await tw.finished
	cerrado.emit()
	queue_free()

## jugador automático (fotos de pantallas): elige otra cosa en la pantalla actual
func _input_fake_mover() -> void:
	match pant:
		"mochila": _bolsillo = (_bolsillo + 1) % BOLSILLOS.size(); _obj = 1
		"equipo": _sel = 2
		"ficha": _pag = (_pag + 1) % 3
		"codice": _csel = 4
		"mapa": _msel = "ciudad_roca"
		"gear": _gsel = 0

## compatibilidad con el jugador automático
func _mostrar(k: String) -> void:
	_popup = []
	if k == "constelacion":
		abrir_constelacion()
		return
	pant = k
	_obj = 0

func abrir_constelacion() -> void:
	j.guardar_lider()
	_const = Constelacion.new()
	get_parent().add_child(_const)
	_const.abrir(j)
	visible = false
	await _const.cerrado
	_const = null
	visible = true

func _atras() -> void:
	_blip()
	if not _popup.is_empty():
		_popup = []
	elif pant == "ficha":
		pant = "equipo"
	elif pant in ["tienda", "pc", "taller", "altar"]:
		_cerrar()
	elif pant != "pausa":
		pant = "pausa"
	else:
		_cerrar()

func _blip(vol := -9.0) -> void:
	j.m.sfx("blip", vol)

func _avisar(s: String) -> void:
	_aviso = s
	_aviso_t = 2.4

# ================================================================ toques y teclas
## (en el celular Godot convierte cada toque en un clic, así que basta con el clic: si también se
## leyera el toque, cada botón se apretaría dos veces)
func _gui_input(ev: InputEvent) -> void:
	var pos := Vector2(-1, -1)
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_RIGHT:
			_atras()
			accept_event()
			return
		if ev.button_index == MOUSE_BUTTON_LEFT:
			pos = ev.position
	if pos.x < 0:
		return
	accept_event()
	var v := (pos - _off) / S
	for i in range(_zonas.size() - 1, -1, -1):
		var z: Array = _zonas[i]
		if (z[0] as Rect2).has_point(v):
			(z[1] as Callable).call()
			return

func _input(ev: InputEvent) -> void:
	if not visible or not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	var k: int = ev.keycode
	if k in [KEY_ESCAPE, KEY_M, KEY_X, KEY_BACKSPACE]:
		get_viewport().set_input_as_handled()
		_atras()
	elif not _popup.is_empty():
		return
	elif pant == "pausa" and k in [KEY_UP, KEY_DOWN, KEY_W, KEY_S]:
		_ip = posmod(_ip + (1 if k in [KEY_DOWN, KEY_S] else -1), _items_pausa().size())
		_blip()
	elif pant == "pausa" and k in [KEY_ENTER, KEY_SPACE, KEY_Z]:
		_elegir_pausa(_items_pausa()[_ip][1])
	elif pant == "mochila" and k in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]:
		_bolsillo = posmod(_bolsillo + (1 if k in [KEY_RIGHT, KEY_D] else -1), BOLSILLOS.size())
		_obj = 0
		_blip()
	elif pant == "mochila" and k in [KEY_UP, KEY_DOWN, KEY_W, KEY_S]:
		_obj = posmod(_obj + (1 if k in [KEY_DOWN, KEY_S] else -1), _lista().size() + 1)
		_blip()
	elif pant == "mochila" and k in [KEY_ENTER, KEY_SPACE, KEY_Z]:
		_tocar_objeto(_obj)
	elif pant == "ficha" and k in [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]:
		_pag = posmod(_pag + (1 if k in [KEY_RIGHT, KEY_D] else -1), 3)
		_blip()
	elif pant in ["ficha", "equipo"] and k in [KEY_UP, KEY_DOWN, KEY_W, KEY_S]:
		_sel = posmod(_sel + (1 if k in [KEY_DOWN, KEY_S] else -1), j.equipo.size())
		_blip()
	elif pant == "equipo" and k in [KEY_ENTER, KEY_SPACE, KEY_Z]:
		_tocar_anima(_sel)

## El dibujo es de 1920×1080 (426×240 puntos); si la pantalla es más ancha (o más alta), va al centro.
var _off := Vector2.ZERO
var _vs := Vector2(1920, 1080)
func _marco() -> void:
	_vs = get_viewport_rect().size
	_off = ((_vs - Vector2(1920, 1080)) * 0.5).floor()
	draw_set_transform(_off, 0.0, Vector2.ONE)
	if size != _vs:   # se giró el celular o cambió la ventana
		set_deferred("size", _vs)

## un rectángulo que ocupa todo el ancho (o el alto) del dibujo se alarga hasta el borde de la pantalla
func _a_borde(r: Rect2) -> Rect2:
	if r.position.x <= 0.0 and r.end.x >= 1917.0:
		r.position.x = -_off.x
		r.size.x = _vs.x
	if r.position.y <= 0.0 and r.end.y >= 1080.0:
		r.position.y = -_off.y
		r.size.y = _vs.y
	return r

func Z(x: float, y: float, w: float, h: float, f: Callable) -> void:
	_zonas.append([Rect2(_ox + x, y, w, h), f])

# ================================================================ dibujo básico (en puntos del juego)
func R(x: float, y: float, w: float, h: float, col) -> void:
	var r := Rect2((_ox + x) * S, y * S, w * S, h * S)
	if _off != Vector2.ZERO:
		r = _a_borde(r)
	draw_rect(r, Color(col))

func I(t: Texture2D, x: float, y: float, w: float, h: float, mod := Color.WHITE) -> void:
	if t:
		var r := Rect2((_ox + x) * S, y * S, w * S, h * S)
		if _off != Vector2.ZERO and _a_borde(r) != r:   # fondo de pantalla completa: copias alrededor
			if t == tex("mapa_region"):
				draw_rect(_a_borde(r), Color("#1f4a78"))   # el mar
			else:
				for dx in [-1, 0, 1]:
					for dy in [-1, 0, 1]:
						if dx != 0 or dy != 0:
							draw_texture_rect(t, Rect2(r.position + Vector2(dx * r.size.x, dy * r.size.y), r.size), false, mod)
		draw_texture_rect(t, r, false, mod)

## dibujo de un ánima o personaje con su proporción, centrado y apoyado en «base»
func D(t: Texture2D, cx: float, base: float, alto: float, mod := Color.WHITE) -> void:
	if not t:
		return
	var sz := t.get_size()
	var a := alto / sz.y
	I(t, cx - sz.x * a / 2.0, base - alto, sz.x * a, alto, mod)

func C(cx: float, cy: float, r: float, col) -> void:
	draw_circle(Vector2((_ox + cx) * S, cy * S), r * S, Color(col))

func ancho(s: String) -> int:
	BitFont._ensure()
	var w := 0
	for ch in s:
		if ch != " " and not _glifos.has(ch) and BitFont.glyphs.has(ch):
			w += BitFont.glyphs[ch].y + 1
			continue
		w += 4 if ch == " " or not _glifos.has(ch) else int(_glifos[ch][1]) + 1
	return maxi(0, w - 1)

## texto con la letra del juego; al = 0 izquierda, 1 centro, 2 derecha
func T(s, x: float, y: float, col, al := 0, sombra = null) -> void:
	var tx := str(s)
	if al == 1:
		x -= ancho(tx) / 2.0
	elif al == 2:
		x -= ancho(tx)
	if sombra != null:
		T(tx, x + 1, y + 1, sombra)
	var c := Color(col)
	var px := roundf(x)
	var py := roundf(y) - 2.0
	for ch in tx:
		if ch != " " and not _glifos.has(ch) and BitFont.glyphs.has(ch):   # signos que solo tiene la letra del diálogo (« » — ▶)
			var bg: Vector2i = BitFont.glyphs[ch]
			draw_texture_rect_region(BitFont.atlas, Rect2((_ox + px) * S, py * S, bg.y * S, 11 * S), Rect2(bg.x, 0, bg.y, 11), c)
			px += bg.y + 1.0
			continue
		if ch == " " or not _glifos.has(ch):
			px += 4
			continue
		var g: Array = _glifos[ch]
		var w := float(g[1])
		draw_texture_rect_region(_fuente, Rect2((_ox + px) * S, py * S, w * S, 11 * S), Rect2(float(g[0]), 0, w, 11), c)
		px += w + 1.0

func partir(s: String, maxw: int) -> Array:
	var out := []
	var linea := ""
	for p in s.split(" "):
		var prueba: String = p if linea == "" else linea + " " + p
		if ancho(prueba) > maxw and linea != "":
			out.append(linea)
			linea = p
		else:
			linea = prueba
	out.append(linea)
	return out

func _redondo(x: float, y: float, w: float, h: float, c) -> void:
	R(x + 2, y, w - 4, h, c)
	R(x + 1, y + 1, w - 2, h - 2, c)
	R(x, y + 2, w, h - 4, c)

func _degradado(x: float, y: float, w: float, h: float, c1: Color, c2: Color) -> void:
	var n := 8
	for i in n:
		R(x, y + h * i / n, w, h / n + 0.5, c1.lerp(c2, float(i) / (n - 1)))

## los paneles del juego (js/hud.js, UI.box)
func caja(x: float, y: float, w: float, h: float, estilo := "light") -> void:
	if estilo == "light":
		_redondo(x + 2, y + 3, w, h, Color(0.06, 0.03, 0.1, 0.35))
		_redondo(x, y, w, h, "#2a1f3e")
		_degradado(x + 1, y + 2, w - 2, h - 4, Color("#fffcf2"), Color("#f1e7d2"))
		R(x + 2, y + 1, w - 4, 1, "#fffcf2")
		R(x + 2, y + h - 2, w - 4, 1, "#f1e7d2")
		R(x + 3, y + 2, w - 6, 1, "#ffffff")
		R(x + 2, y + h - 3, w - 4, 1, "#d9c9a6")
		R(x + 2, y + 3, 1, h - 6, "#e8dcc0")
		R(x + w - 3, y + 3, 1, h - 6, "#d9c9a6")
	elif estilo == "dark":
		_redondo(x, y, w, h, Color(0.07, 0.055, 0.125, 0.88))
		R(x + 2, y, w - 4, 1, "#6a5a98")
		R(x + 2, y + h - 1, w - 4, 1, "#3a3060")
		R(x, y + 2, 1, h - 4, "#4a3e78")
		R(x + w - 1, y + 2, 1, h - 4, "#3a3060")
	else:   # panel
		_redondo(x, y, w, h, "#2a1f3e")
		_degradado(x + 1, y + 1, w - 2, h - 2, Color("#fbf6ea"), Color("#ede3cf"))
		R(x + 1, y + 1, w - 2, 1, "#ffffff")

func barra(x: float, y: float, w: float, h: float, f: float, col, fondo = "#38304a") -> void:
	R(x - 1, y - 1, w + 2, h + 2, "#1c1824")
	R(x, y, w, h, fondo)
	var fw := roundf(w * clampf(f, 0.0, 1.0))
	R(x, y, fw, h, col)
	if h > 2:
		R(x, y, fw, 1, Color(col).lightened(0.18))

func color_ps(r: float) -> String:
	return "#48d058" if r > 0.5 else ("#f0c030" if r > 0.2 else "#f04838")

func insignia(t: String, x: float, y: float) -> void:
	var c := Color(j.TIPO_COL[t])
	R(x, y, 30, 9, "#1c1824")
	R(x + 1, y + 1, 28, 7, c)
	R(x + 1, y + 1, 28, 1, c.lightened(0.2))
	T(TIPOS[t][1], x + 15, y + 1, "#ffffff", 1)

## botón para el celular (el juego en JavaScript usaba también las teclas Z y X)
func boton(s: String, x: float, y: float, w: float, h: float, f: Callable, oscuro := true) -> void:
	caja(x, y, w, h, "dark" if oscuro else "panel")
	T(s, x + w / 2.0, y + (h - 7) / 2.0, "#ffe8a0" if oscuro else "#2a2236", 1)
	Z(x, y, w, h, f)

static func tex(n: String) -> Texture2D:
	if not _tex.has(n):
		var p := "res://arte/menu/%s.png" % n
		_tex[n] = load(p) if ResourceLoader.exists(p) else null
	return _tex[n]

## ícono teñido (las pociones de colores, como js/iconos.js)
static func tenido(n: String, col: String) -> Texture2D:
	var key := n + col
	if _tex.has(key):
		return _tex[key]
	var t := tex(n)
	if t == null or col == "":
		return t
	var img := t.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var h := Color(col).h
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x, y)
			if p.a > 0.0 and p.s > 0.25 and p.v > 0.15:
				img.set_pixel(x, y, Color.from_hsv(h, maxf(p.s, 0.5), p.v, p.a))
	_tex[key] = ImageTexture.create_from_image(img)
	return _tex[key]

func icono_obj(k: String) -> Texture2D:
	return tenido(obj(k)[4], obj(k)[5])

## cuadro de la animación de reposo de un ánima (vel = 0: el primero)
func cuadro(k: String, vel := 6.0) -> Texture2D:
	var key := "anima_" + k
	if not _tex.has(key):
		var fr: Array = Arte.tira(k, "reposo", "frente")
		if fr.is_empty():
			fr = Arte.frames("animas", k, "reposo", "frente")
		_tex[key] = fr
	var fr2: Array = _tex[key]
	return null if fr2.is_empty() else fr2[int(_t * vel) % fr2.size()]

# ================================================================ datos
func _nombre(k: String) -> String:
	if j.ANIMA.has(k):
		return j.ANIMA[k][0]
	return k.capitalize()

## estadísticas como en el juego (js/game.js, calcStats) con genes medios; los PS son los del combate de esta prueba
static func stats(k: String, nivel: int) -> Dictionary:
	_cargar()
	var b: Dictionary = ESP.get(k, {}).get("stats", {"hp": 50, "atk": 50, "def": 50, "esp": 50, "vel": 50})
	var out := {"hp": 26 + nivel * 3}
	for s in ["atk", "def", "esp", "vel"]:
		out[s] = int(floor((float(b[s]) * 2.0 + 15.0) * nivel / 100.0)) + 5
	return out

func _hp(e: Dictionary) -> int:
	var mx: int = 26 + int(e.nivel) * 3
	return mx if int(e.hp) < 0 else int(e.hp)

func _esencia(e: Dictionary) -> int:
	var tab := Constelacion.tablero(e.k)
	if tab.is_empty():
		return 0
	return Constelacion.puntos(int(e.nivel), tab, j.tableros.get(e.k, []))

func _lista() -> Array:
	var out := []
	for k in j.mochila:
		if int(j.mochila[k]) > 0 and bolsillo(k) == _bolsillo:
			out.append(k)
	out.sort()
	return out

# ================================================================ pantallas
func _draw() -> void:
	_marco()
	_zonas.clear()
	_ox = 0.0
	Z(0, 0, 426, 240, func(): pass)   # los toques fuera de los botones no pasan al juego
	match pant:
		"pausa": _pausa()
		"equipo": _equipo()
		"ficha": _ficha()
		"mochila": _mochila()
		"tarjeta": _tarjeta()
		"tienda": _tienda()
		"pc": _pc()
		"gear": _gear()
		"misiones": _misiones()
		"codice": _codice()
		"mapa": _mapa()
		"taller": _taller()
		"altar": _altar()
	_ox = 0.0
	if _aviso_t > 0.0:
		var w := ancho(_aviso) + 20
		var a := minf(1.0, _aviso_t * 3.0)
		_redondo(213 - w / 2.0, 206, w, 20, Color(0.07, 0.055, 0.125, 0.92 * a))
		T(_aviso, 213, 212, Color(1, 0.95, 0.75, a), 1)
	if not _popup.is_empty():
		_dibujar_popup()

# ---------------------------------------------------------------- pausa
func _items_pausa() -> Array:
	var it := [["ÁNIMAS", "equipo", "menu_equipo"], ["MOCHILA", "mochila", "menu_mochila"],
		["CONSTELACIÓN", "constelacion", "nodo_esp"], ["EQUIPO", "gear", "it_amuleto"], ["MISIONES", "misiones", "menu_ficha"], ["CÓDICE", "codice", "menu_equipo"], ["MAPA", "mapa", "menu_ficha"], ["FICHA", "tarjeta", "menu_ficha"], ["CERRAR", "cerrar", "menu_cerrar"]]
	if not j.flags.get("got_dex", false):   # el Códice y el mapa los da la Profesora
		it = it.filter(func(x): return not x[1] in ["codice", "mapa"])
	if j.mapa == "dng":
		it.insert(1, ["ESCAPAR", "escapar", "it_cuerda"])
	return it

func _elegir_pausa(k: String) -> void:
	j.m.sfx("blip", -6.0)
	match k:
		"cerrar": _cerrar()
		"constelacion": abrir_constelacion()
		"equipo":
			_sel = 0
			pant = "equipo"
		"escapar": _escapar()
		"gear":
			_gsel = -1
			_gfil = 0
			pant = "gear"
		_: pant = k

func _pausa() -> void:
	var it := _items_pausa()
	var rx := 426.0 - 116.0
	var ry := 26.0
	var rw := 112.0
	var paso := minf(17.0, floorf((240.0 - ry - 34.0) / it.size()))   # que siempre quepa en la pantalla
	var rh := 30.0 + it.size() * paso
	R(rx, ry, rw, rh, "#2a2236")
	R(rx + 1, ry + 1, rw - 2, rh - 2, "#fbf7ee")
	R(rx + 1, ry + 1, rw - 2, 22, "#3a3058")
	R(rx + 1, ry + 23, rw - 2, 1, "#6c8cd8")
	T(String(j.m.L.get("nombre", "")), rx + 6, ry + 3, "#ffffff")
	T("$%d" % j.dinero, rx + 6, ry + 12, "#ffe080")
	T("★%d" % j.medallas(), rx + rw - 6, ry + 12, "#ffd048", 2)
	for i in it.size():
		var y := ry + 27 + i * paso
		var sel: bool = i == _ip
		if sel:
			R(rx + 3, y - 1, rw - 6, paso - 1, "#e4ecff")
			R(rx + 3, y - 1, 2, paso - 1, "#6c8cd8")
		var by := y + 3 + (roundf(sin(_t * 8.0)) if sel else 0.0) - (17.0 - paso) / 2.0
		I(tex(it[i][2]), rx + 6, by - 4, 16, 16, Color(1, 1, 1, 1.0 if sel else 0.75))
		T(it[i][0], rx + 24, y + 3 - (17.0 - paso) / 2.0, "#2a2236" if sel else "#5a5070")
		if it[i][1] == "constelacion" and _esencia(j.equipo[0]) > 0 and int(_t * 2.0) % 2 == 0:
			T("★", rx + rw - 8, y + 3, "#e8a020", 2)
		var ii: int = i
		var k: String = it[i][1]
		Z(rx, y - 1, rw, paso, func():
			_ip = ii
			_elegir_pausa(k))
	# objetivo actual (abajo a la izquierda)
	var obj: String = j.objetivo()
	var lineas := partir(obj, 280)
	var h := 18.0 + lineas.size() * 11
	caja(4, 240 - h - 4, 300, h, "dark")
	T("Objetivo", 12, 240 - h + 1, "#ffd048")
	for i in lineas.size():
		T(lineas[i], 12, 240 - h + 13 + i * 11, "#e8e0f8")

# ---------------------------------------------------------------- ánimas (vitrina + lista)
func _tocar_anima(i: int) -> void:
	_sel = i
	_blip()
	var ops := [["DATOS", func():
		_popup = []
		_pag = 0
		pant = "ficha"]]
	if i > 0:
		ops.append(["PONER PRIMERO", func():
			_popup = []
			j.poner_primero(i)
			_avisar("%s ahora te sigue y pelea." % _nombre(j.equipo[0].k))
			_sel = 0])
	ops.append(["CONSTELACIÓN", func():
		_popup = []
		if i == 0:
			abrir_constelacion()
		else:
			_avisar("Ponla primero para ver su Constelación.")])
	ops.append(["SALIR", func(): _popup = []])
	_popup = ops
	_popup_tit = ""
	_popup_pos = Vector2(306, minf(24.0 + i * 36.0, 240.0 - 14.0 - ops.size() * 17.0))

func _equipo() -> void:
	var eq: Array = j.equipo
	_sel = clampi(_sel, 0, eq.size() - 1)
	var e: Dictionary = eq[_sel]
	var info: Array = j.ANIMA[e.k]
	var tc := Color(j.TIPO_COL[info[1][0]])
	var st := stats(e.k, e.nivel)
	if not _puntos:
		var img := Image.create(426, 240, false, Image.FORMAT_RGBA8)
		img.fill(Color("#231d33"))
		for y in range(0, 240, 8):
			for x in range(4 if (y / 8) % 2 == 1 else 0, 426, 8):
				img.set_pixel(x, y, Color("#2e2742"))
		_puntos = ImageTexture.create_from_image(img)
	I(_puntos, 0, 0, 426, 240)
	# vitrina
	var hp := _hp(e)
	var dead := hp <= 0
	R(8, 8, 170, 224, "#14101e")
	R(9, 9, 168, 222, (Color("#806868") if dead else tc).lerp(Color("#231d33"), 0.72))
	C(93, 108, 50, Color(tc.lerp(Color.WHITE, 0.3), 0.3))
	R(52, 146, 82, 3, Color(0.04, 0.03, 0.07, 0.4))
	D(cuadro(e.k), 93, 150, 96, Color(1, 1, 1, 0.55 if dead else 1.0))
	T(info[0], 16, 14, "#ffffff")
	T("Nv %d" % e.nivel, 170, 14, "#e0d8f0", 2)
	for i in info[1].size():
		insignia(info[1][i], 16 + i * 33, 28)
	var mx: int = st.hp
	var r := float(maxi(0, hp)) / mx
	T("PS", 16, 158, "#ffd060")
	R(34, 160, 136, 5, "#14101e")
	R(35, 161, roundf(134 * r), 3, color_ps(r))
	T("DEBILITADA" if dead else "%d/%d" % [hp, mx], 170, 169, "#ff8080" if dead else "#ffffff", 2)
	var nec: int = int(e.nivel) * 12
	R(34, 180, 136, 2, "#14101e")
	R(34, 180, roundf(136 * clampf(float(e.exp) / nec, 0, 1)), 2, "#58a8f0")
	T("EXP", 14, 177, "#8ac0f0")
	T("ATQ %d   DEF %d" % [st.atk, st.def], 16, 188, "#c8c0dc")
	T("ESP %d   VEL %d" % [st.esp, st.vel], 16, 200, "#c8c0dc")
	if _esencia(e) > 0:
		T("★ Esencia por gastar", 16, 215, "#ffd060")
	# lista
	T("Toca un ánima para ver opciones.", 188, 8, "#ffd060")
	boton("VOLVER", 362, 2, 60, 18, func(): _atras())
	for i in eq.size():
		var c: Dictionary = eq[i]
		var y := 24.0 + i * 36.0
		var sel: bool = i == _sel
		var hc := _hp(c)
		var d := hc <= 0
		var mc: int = 26 + int(c.nivel) * 3
		var q := float(maxi(0, hc)) / mc
		R(186, y, 232, 34, "#ffd060" if sel else "#14101e")
		R(187, y + 1, 230, 32, "#4a2c34" if d else ("#3d3356" if sel else "#2b2440"))
		var bob := float(int(_t * 4.0) % 2) if sel and not d else 0.0
		D(cuadro(c.k, 0.0), 205, y + 33 - bob, 30)
		T(_nombre(c.k), 228, y + 5, "#ffffff")
		T("Nv%d" % c.nivel, 228, y + 18, "#b8b0cc")
		if _esencia(c) > 0 and int(_t * 2.0) % 2 == 0:
			T("★", 290, y + 3, "#ffd060")
		if i == 0:
			T("· te sigue", 228 + ancho("Nv%d" % c.nivel) + 4, y + 18, "#8a80a8")
		R(300, y + 9, 108, 4, "#14101e")
		R(301, y + 10, roundf(106 * q), 2, color_ps(q))
		T("DEB" if d else "%d/%d" % [hc, mc], 408, y + 18, "#ff8080" if d else "#e0d8f0", 2)
		var ii: int = i
		Z(186, y, 232, 34, func(): _tocar_anima(ii))

# ---------------------------------------------------------------- ficha (Datos / Ataques / Evolución)
## mosaico que se desliza (como screenBg del juego): una sola imagen en vez de ~400 rectángulos
func _fondo_cuadros(c1: String, c2: String) -> void:
	var key := c1 + c2
	if not _cuadros.has(key):
		var img := Image.create(458, 272, false, Image.FORMAT_RGBA8)
		img.fill(Color(c1))
		for y in range(0, 272, 16):
			for x in range(0, 458, 16):
				if ((x + y) / 16) % 2 == 0:
					img.fill_rect(Rect2i(x, y, 8, 8), Color(c2))
		_cuadros[key] = ImageTexture.create_from_image(img)
	var o := fmod(_t * 8.0, 16.0)
	# en puntos de pantalla, cubriendo también los bordes de un celular alargado
	var t: Texture2D = _cuadros[key]
	var x := -_off.x - 72.0 + fposmod(o * S, 72.0)
	while x < _vs.x - _off.x:
		var y := -_off.y - 72.0 + fposmod(o * S, 72.0)
		while y < _vs.y - _off.y:
			# 448×256 del mosaico = 28×16 cuadros exactos: las copias calzan sin costura
			draw_texture_rect_region(t, Rect2(x, y, 2016, 1152), Rect2(0, 0, 448, 256))
			y += 1152.0
		x += 2016.0

func _ficha() -> void:
	var e: Dictionary = j.equipo[clampi(_sel, 0, j.equipo.size() - 1)]
	var info: Array = j.ANIMA[e.k]
	var esp: Dictionary = ESP.get(e.k, {})
	var st := stats(e.k, e.nivel)
	_fondo_cuadros("#f0e8d8", "#e8dcc8")
	R(0, 0, 426, 20, "#2a2236")
	_ox = 53.0
	var pags := ["Datos", "Ataques", "Evolución"]
	for k in 3:
		var x := 8.0 + k * 70
		R(x, 3, 64, 14, "#f8d048" if k == _pag else "#4a4060")
		T(pags[k], x + 32, 6, "#2a2236" if k == _pag else "#c8c0d8", 1)
		var kk: int = k
		Z(x, 0, 64, 20, func():
			_pag = kk
			_blip())
	_ox = 0.0
	boton("VOLVER", 362, 1, 60, 18, func(): _atras())
	_ox = 53.0
	# retrato (tócalo para ver la siguiente ánima del equipo)
	R(8, 26, 100, 100, "#1c1824")
	R(9, 27, 98, 98, "#fdfaf2")
	R(9, 90, 98, 35, Color(Color(j.TIPO_COL[info[1][0]]), 0.25))
	R(36, 110, 44, 4, Color(0, 0, 0, 0.12))
	D(cuadro(e.k), 58, 116, 86)
	if j.equipo.size() > 1:
		boton("← ÁNIMA", 8, 186, 48, 18, func():
			_sel = posmod(_sel - 1, j.equipo.size())
			_mov = 0
			_blip(), false)
		boton("ÁNIMA →", 60, 186, 48, 18, func():
			_sel = (_sel + 1) % j.equipo.size()
			_mov = 0
			_blip(), false)
		T("%d de %d" % [_sel + 1, j.equipo.size()], 58, 210, "#a098a8", 1)
	T("Nº%03d" % int(esp.get("id", 0)), 12, 130, "#5a5068")
	T(info[0], 12, 142, "#2a2236")
	T("Nv %d" % e.nivel, 12, 154, "#5a5068")
	for i in info[1].size():
		insignia(info[1][i], 12 + i * 33, 168)
	var x0 := 118.0
	if _pag == 0:
		caja(x0, 26, 196, 206, "panel")
		var hp := _hp(e)
		T("PS", x0 + 8, 33, "#e8a020")
		barra(x0 + 26, 36, 110, 3, float(hp) / st.hp, color_ps(float(hp) / st.hp))
		T("%d/%d" % [hp, st.hp], x0 + 186, 33, "#2a2236", 2)
		var filas := [["Ataque", st.atk], ["Defensa", st.def], ["Especial", st.esp], ["Velocidad", st.vel]]
		for k in filas.size():
			T(filas[k][0], x0 + 10, 50 + k * 13, "#5a5068")
			T(str(filas[k][1]), x0 + 100, 50 + k * 13, "#2a2236", 2)
		var nec: int = int(e.nivel) * 12
		T("Exp. para subir: %d" % maxi(0, nec - int(e.exp)), x0 + 10, 106, "#5a5068")
		barra(x0 + 10, 120, 176, 3, float(e.exp) / nec, "#58a8f0")
		# Constelación (en el juego aquí van Estilo y Vínculo, que aún no existen en esta prueba)
		var own: Array = j.tableros.get(e.k, [])
		T("Constelación", x0 + 10, 132, "#2a2236")
		T("Esencia: %d   Nodos: %d" % [_esencia(e), maxi(0, own.size() - 1)], x0 + 10, 146, "#5a5068")
		var lineas := partir(str(esp.get("desc", "")), 176)
		for k in mini(4, lineas.size()):
			T(lineas[k], x0 + 10, 164 + k * 12, "#8a8098")
		if _sel == 0:
			boton("VER CONSTELACIÓN", x0 + 40, 214, 116, 14, func(): abrir_constelacion(), false)
	elif _pag == 1:
		var movs: Array = j.movs_de(e.k)
		for k in 4:
			var y := 26.0 + k * 25
			caja(x0, y, 196, 24, "panel")
			if k >= movs.size():
				T("%d. (libre)" % (k + 1), x0 + 10, y + 8, "#a098a8")
				continue
			var mv: Array = j.MOV[movs[k]]
			if k == _mov:
				R(x0 + 2, y + 2, 192, 20, "#fff4c8")
			var kk: int = k
			Z(x0, y, 196, 24, func():
				_mov = kk
				_blip())
			R(x0 + 1, y + 1, 4, 22, j.TIPO_COL[mv[1]])
			T("%d. %s" % [k + 1, mv[0]], x0 + 10, y + 3, "#2a2236")
			insignia(mv[1], x0 + 158, y + 3)
			T(FORMA.get(mv[4], ""), x0 + 10, y + 13, "#5a5068")
			T("Pot", x0 + 104, y + 13, "#8a8098")
			T(str(mv[2]) if mv[2] > 0 else "-", x0 + 140, y + 13, "#5a5068", 2)
			T("Rec", x0 + 148, y + 13, "#8a8098")
			T(("%.1f" % mv[3]).trim_suffix(".0") + "s", x0 + 188, y + 13, "#5a5068", 2)
		# detalle del ataque elegido (en el juego aquí van los guardados; en esta prueba cada
		# ánima tiene sus 4 ataques fijos)
		caja(x0, 128, 196, 104, "panel")
		_mov = clampi(_mov, 0, movs.size() - 1)
		var dm: Array = j.MOV[movs[_mov]]
		T(dm[0], x0 + 8, 133, "#2a2236")
		insignia(dm[1], x0 + 158, 132)
		var ly := 147.0
		for ln in partir(FORMA_TXT.get(dm[4], ""), 180):
			T(ln, x0 + 8, ly, "#5a5068")
			ly += 11
		var fuerte := []
		var debil := []
		for t in j.TABLA.get(dm[1], {}):
			if j.TABLA[dm[1]][t] > 1.0:
				fuerte.append(TIPOS[t][0])
			else:
				debil.append(TIPOS[t][0])
		ly += 3
		if dm[2] > 0:
			for ln in partir("Muy eficaz contra: " + (", ".join(fuerte) if not fuerte.is_empty() else "ninguno"), 180):
				T(ln, x0 + 8, ly, "#2a8a40")
				ly += 11
			if not debil.is_empty():
				for ln in partir("Poco eficaz contra: " + ", ".join(debil), 180):
					T(ln, x0 + 8, ly, "#b04838")
					ly += 11
		T("Toca un ataque para ver su detalle.", x0 + 98, 220, "#a098a8", 1)
	else:
		caja(x0, 26, 196, 206, "panel")
		var etapa := int(ESP.get(e.k, {}).get("stage", 1))
		T("Etapa %d" % etapa, x0 + 10, 34, "#2a2236")
		var evo: Array = j.EVO.get(e.k, [])
		var txt := "No evoluciona."
		var a := ""
		if not evo.is_empty():
			a = evo[0]
			txt = "Evoluciona a %s al Nv %d." % [_nombre(a), evo[1]]
		elif esp.get("evo") is Dictionary and esp.evo.has("to"):
			a = esp.evo.to
			txt = "Evoluciona a %s al Nv %d." % [_nombre(a), int(esp.evo.lv)]
		var lineas := partir(txt, 176)
		for k in lineas.size():
			T(lineas[k], x0 + 10, 50 + k * 12, "#5a5068")
		if a != "":
			for q in 2:
				var kk: String = e.k if q == 0 else a
				var xx := x0 + 22 + q * 92
				R(xx - 2, 138, 52, 52, "#1c1824")
				R(xx - 1, 139, 50, 50, "#fdfaf2")
				D(cuadro(kk, 0.0), xx + 24, 186, 44)
				T(_nombre(kk), xx + 24, 196, "#2a2236", 1)
			T("→", x0 + 98, 160, "#8a8098", 1)

# ---------------------------------------------------------------- mochila
func _hacer_cuero() -> void:
	if _cuero:
		return
	var img := Image.create(426, 240, false, Image.FORMAT_RGBA8)
	var cs := [Color("#5a3418"), Color("#8e5a32"), Color("#7a4826"), Color("#74442a")]
	for y in 240:
		for x in 426:
			var n := float(hash(Vector2i(x >> 1, y >> 1)) % 1000) / 1000.0
			var v := 0.5 + sin(x * 0.05 + y * 0.03) * 0.08
			img.set_pixel(x, y, cs[0] if n < 0.08 else (cs[1] if n > 0.94 else (cs[2] if v > 0.53 else cs[3])))
	var hilo := Color("#f0d4a0")
	for x in range(3, 423, 4):
		for d in 2:
			img.set_pixel(x + d, 2, img.get_pixel(x + d, 2).lerp(hilo, 0.5))
			img.set_pixel(x + d, 237, img.get_pixel(x + d, 237).lerp(hilo, 0.5))
	for y in range(3, 237, 4):
		for d in 2:
			img.set_pixel(2, y + d, img.get_pixel(2, y + d).lerp(hilo, 0.5))
			img.set_pixel(423, y + d, img.get_pixel(423, y + d).lerp(hilo, 0.5))
	_cuero = ImageTexture.create_from_image(img)

func _tocar_objeto(i: int) -> void:
	var lista := _lista()
	_obj = i
	if i >= lista.size():
		_atras()
		return
	_blip()
	var k: String = lista[i]
	if k == "repelente":
		j.mochila[k] = int(j.mochila[k]) - 1
		j.repelente_pasos += 100
		j.m.sfx("aparece", -6.0)
		_avisar("Usaste un Repelente: no saldrán ánimas salvajes por un rato.")
		return
	if bolsillo(k) == 1:
		_avisar("Úsala en un combate con un ánima salvaje (botón Atrapar).")
		return
	if k == "cuerda" or k == "piedra_retorno":
		if j.mapa != "dng":
			_avisar("Solo funciona dentro de una Grieta Ánima.")
			return
		_salir_con(k)
		return
	if not usable(k):
		_avisar("Ahora no se puede usar.")
		return
	_popup_tit = ""
	_popup_pos = Vector2(53 + 236, 130)
	_popup = [["USAR", func(): _elegir_anima(k)], ["SALIR", func(): _popup = []]]

## salir de la grieta: una habilidad (Mente o Roca), la Piedra Retorno o una Cuerda Huida
func _escapar() -> void:
	var ops := []
	var es: Dictionary = j.escapista()
	if not es.is_empty():
		ops.append(["HABILIDAD (%s)" % _nombre(es.k).to_upper(), func(): _salir_con("habilidad")])
	if int(j.mochila.get("piedra_retorno", 0)) > 0:
		ops.append(["PIEDRA RETORNO", func(): _salir_con("piedra_retorno")])
	if int(j.mochila.get("cuerda", 0)) > 0:
		ops.append(["CUERDA HUIDA ×%d" % int(j.mochila.cuerda), func(): _salir_con("cuerda")])
	if ops.is_empty():
		_avisar("No tienes cómo escapar: hace falta una Cuerda Huida, la Piedra Retorno o un ánima Mente o Roca.")
		return
	ops.append(["CANCELAR", func(): _popup = []])
	_popup = ops
	_popup_tit = "¿Cómo sales de la grieta?"
	_popup_pos = Vector2(150, 60)

func _salir_con(como: String) -> void:
	_popup = []
	match como:
		"habilidad":
			var es: Dictionary = j.escapista()
			var tp: Array = Jugar.ANIMA.get(es.k, ["", []])[1]
			j._tras_menu = "¡%s usó %s! Sales de la grieta." % [_nombre(es.k), "Teletransporte" if "mente" in tp else "Excavar"]
		"piedra_retorno":
			j._tras_menu = "La Piedra Retorno brilla... ¡Sales de la grieta!"
		"cuerda":
			j.mochila.cuerda = int(j.mochila.cuerda) - 1
			j._tras_menu = "¡Usaste la Cuerda Huida! Sales de la grieta."
	_cerrar()

func _elegir_anima(k: String) -> void:
	j.guardar_lider()
	var ops := []
	for i in j.equipo.size():
		var e: Dictionary = j.equipo[i]
		var ii: int = i
		ops.append(["%s  %d/%d" % [_nombre(e.k), _hp(e), 26 + int(e.nivel) * 3], func(): _usar_en(k, ii)])
	ops.append(["CANCELAR", func(): _popup = []])
	_popup = ops
	_popup_tit = ("¿A quién se lo equipas?" if obj(k)[6].has("held") else "¿Usar %s en qué ánima?") % obj(k)[0]
	_popup_pos = Vector2(53 + 150, 46)

## usa un objeto en la primera ánima (lo usa el jugador automático)
func _usar(k: String) -> void:
	_usar_en(k, 0)

func _usar_en(k: String, i: int) -> void:
	_popup = []
	j.guardar_lider()
	var e: Dictionary = j.equipo[i]
	var d: Dictionary = obj(k)[6]
	if d.has("held"):   # amuleto: se equipa (el que tenía vuelve a la mochila)
		if e.get("obj", "") != "":
			j.dar(e.obj, 1)
		j.mochila[k] = int(j.mochila[k]) - 1
		e.obj = k
		j.m.sfx("aparece", -6.0)
		_avisar("%s lleva ahora %s." % [_nombre(e.k), obj(k)[0]])
		return
	if k == "caramelo":
		j.mochila[k] = int(j.mochila[k]) - 1
		j.subir_nivel(i)
		_avisar("¡%s sube al nivel %d!" % [_nombre(e.k), int(e.nivel)])
		return
	if d.has("resetTalents"):
		j.mochila[k] = int(j.mochila[k]) - 1
		j.tableros.erase(e.k)
		_avisar("%s olvidó sus nodos: puedes volver a repartir su esencia." % _nombre(e.k))
		return
	if d.has("evoItem"):
		var dest: String = Jugar.evo_destino(e, k, j.L_cueva(), Reloj.de_dia())
		if dest == "":
			_avisar("No tendrá ningún efecto.")
			return
		j.mochila[k] = int(j.mochila[k]) - 1
		_cerrar()
		j.evolucionar_con(i, dest)
		return
	var mx: int = 26 + int(e.nivel) * 3
	var hp := _hp(e)
	if d.has("revive"):
		if hp > 0:
			_avisar("No tendrá ningún efecto.")
			return
		j.mochila[k] = int(j.mochila[k]) - 1
		e.hp = int(mx * float(d.revive))
		if i == 0:
			j._hp_yo = e.hp
		j.m.sfx("aparece", -6.0)
		_avisar("%s vuelve a estar en pie." % _nombre(e.k))
		return
	if hp <= 0:
		_avisar("Está debilitada: necesita un Revivir.")
		return
	if hp >= mx:
		_avisar("No tendrá ningún efecto.")
		return
	j.mochila[k] = int(j.mochila[k]) - 1
	var nuevo := mini(mx, hp + int(obj(k)[2]))
	e.hp = -1 if nuevo >= mx else nuevo
	if i == 0:
		j._hp_yo = e.hp
	j.m.sfx("aparece", -6.0)
	_avisar("%s recuperó %d PS." % [_nombre(e.k), nuevo - hp])

func _mochila() -> void:
	_hacer_cuero()
	I(_cuero, 0, 0, 426, 240)
	_ox = 53.0
	var b: Array = BOLSILLOS[_bolsillo]
	var col := Color(b[2])
	# mochila dibujada y dinero
	I(tex("mochila"), 4, 6 + roundf(sin(_t * 2.0)), 96, 96)
	caja(6, 112, 92, 18, "dark")
	R(12, 117, 8, 8, "#a87810")
	R(13, 118, 6, 6, "#f8d048")
	R(14, 119, 2, 2, "#fff8c0")
	T("$%d" % j.dinero, 92, 117, "#ffe8a0", 2)
	T("MOCHILA", 52, 136, "#f8e0b0", 1)
	# pestañas
	for k in BOLSILLOS.size():
		var x0 := 104.0 + k * 42
		var sel: bool = k == _bolsillo
		var c := Color(BOLSILLOS[k][2])
		R(x0, 4 if sel else 7, 40, 22 if sel else 18, "#1c1420")
		R(x0 + 1, 5 if sel else 8, 38, 20 if sel else 16, c if sel else c.darkened(0.35))
		R(x0 + 1, 5 if sel else 8, 38, 1, c.lightened(0.35) if sel else c.darkened(0.1))
		I(tex(BOLSILLOS[k][1]), x0 + 12, 7 if sel else 9, 16, 16)
		var kk: int = k
		Z(x0, 2, 40, 24, func():
			if _bolsillo != kk:
				_bolsillo = kk
				_obj = 0
				_blip())
	# lista
	var lista := _lista()
	_obj = mini(_obj, lista.size())
	R(104, 26, 212, 116, "#1c1420")
	R(105, 27, 210, 114, "#f8f0e0")
	R(105, 27, 210, 2, col)
	T(String(b[0]).to_upper(), 110, 32, col.darkened(0.35))
	T("%d objeto%s" % [lista.size(), "" if lista.size() == 1 else "s"], 310, 32, "#8a7a6a", 2)
	for k in mini(7, lista.size() + 1):
		var y := 44.0 + k * 14
		var sel: bool = k == _obj
		if sel:
			R(106, y - 3, 208, 14, col.lightened(0.55))
			R(106, y - 3, 3, 14, col)
		elif k % 2 == 1:
			R(106, y - 3, 208, 14, "#f0e6d2")
		var kk: int = k
		Z(106, y - 3, 208, 14, func(): _tocar_objeto(kk))
		if k == lista.size():
			T("CERRAR", 132, y, "#5a4a3a")
			continue
		var id: String = lista[k]
		I(icono_obj(id), 112, y - 5, 16, 16)
		T(obj(id)[0], 132, y, "#1c1420" if sel else "#3a2e28")
		var qt := "×%d" % int(j.mochila[id])
		var w := ancho(qt) + 6
		R(310 - w, y - 2, w, 10, col if sel else Color("#d8ccb4"))
		T(qt, 313 - w, y, "#ffffff" if sel else "#4a3a2e")
	if lista.is_empty():
		T("Este bolsillo está vacío.", 210, 80, "#9a8a7a", 1)
	# descripción
	caja(4, 148, 312, 88)
	R(12, 158, 40, 40, "#1c1420")
	R(13, 159, 38, 38, col.lightened(0.6))
	R(13, 159, 38, 1, "#ffffff")
	if _obj < lista.size():
		var id: String = lista[_obj]
		var o: Array = obj(id)
		I(icono_obj(id), 16, 162, 32, 32)
		T(o[0], 60, 158, col.darkened(0.4))
		T("Esfera · úsala en combate" if bolsillo(id) == 1 else ("Valor: $%d" % o[3] if o[3] > 0 else ""), 60, 170, "#8a7a6a")
		var lineas := partir(o[1], 248)
		for k in mini(4, lineas.size()):
			T(lineas[k], 60, 184 + k * 12, "#2a2236")
		if usable(id) or id == "repelente":
			boton("EQUIPAR" if bolsillo(id) == 2 else "USAR", 248, 212, 56, 16, func(): _tocar_objeto(_obj), false)
	else:
		T("Cerrar la mochila.", 60, 162, "#2a2236")
	_ox = 0.0
	boton("VOLVER", 362, 4, 60, 18, func(): _atras())

# ---------------------------------------------------------------- tienda (js/shop: comprar y vender)
var _venta: Array = []    # lo que vende la tienda
var _vender := false
func abrir_tienda(jugar, lista: Array) -> void:
	abrir(jugar)
	pant = "tienda"
	_venta = lista
	_obj = 0

func _lista_tienda() -> Array:
	if not _vender:
		return _venta
	var out := []
	for k in j.mochila:
		if int(j.mochila[k]) > 0 and obj(k)[3] > 0 and bolsillo(k) != 4:
			out.append(k)
	out.sort()
	return out

func _tienda() -> void:
	_hacer_cuero()
	I(_cuero, 0, 0, 426, 240)
	_ox = 53.0
	var col := Color("#4a88d8") if not _vender else Color("#d8a030")
	caja(4, 4, 92, 40, "dark")
	T("TIENDA", 50, 10, "#f8e0b0", 1)
	T("$%d" % j.dinero, 50, 26, "#ffe8a0", 1)
	for t in 2:
		var x0 := 104.0 + t * 70
		var sel: bool = (t == 1) == _vender
		R(x0, 4 if sel else 7, 68, 22 if sel else 18, "#1c1420")
		R(x0 + 1, 5 if sel else 8, 66, 20 if sel else 16, col if sel else Color("#6a5a4a"))
		T(["COMPRAR", "VENDER"][t], x0 + 34, 11 if sel else 12, "#ffffff", 1)
		var tt: int = t
		Z(x0, 2, 68, 24, func():
			_vender = tt == 1
			_obj = 0
			_blip())
	var lista := _lista_tienda()
	_obj = mini(_obj, maxi(0, lista.size() - 1))
	R(104, 26, 212, 160, "#1c1420")
	R(105, 27, 210, 158, "#f8f0e0")
	R(105, 27, 210, 2, col)
	var ini := clampi(_obj - 5, 0, maxi(0, lista.size() - 10))
	for n in mini(10, lista.size()):
		var k := ini + n
		var id: String = lista[k]
		var y := 34.0 + n * 15
		var sel: bool = k == _obj
		if sel:
			R(106, y - 3, 208, 15, col.lightened(0.55))
			R(106, y - 3, 3, 15, col)
		elif n % 2 == 1:
			R(106, y - 3, 208, 15, "#f0e6d2")
		I(icono_obj(id), 112, y - 5, 16, 16)
		T(obj(id)[0], 132, y, "#1c1420")
		var precio: int = obj(id)[3] if not _vender else obj(id)[3] / 2
		T("$%d" % precio, 310, y, "#4a3a2e", 2)
		if _vender:
			T("×%d" % int(j.mochila[id]), 262, y, "#8a7a6a", 2)
		var kk: int = k
		Z(106, y - 3, 208, 15, func():
			if _obj == kk:
				_comprar(id)
			else:
				_obj = kk
				_blip())
	if lista.is_empty():
		T("No tienes nada que vender." if _vender else "", 210, 80, "#9a8a7a", 1)
	caja(4, 190, 312, 46)
	if _obj < lista.size():
		var id: String = lista[_obj]
		T(obj(id)[0] + ("   (tienes %d)" % int(j.mochila.get(id, 0))), 12, 196, col.darkened(0.4))
		var ls := partir(obj(id)[1], 228)
		for k in mini(2, ls.size()):
			T(ls[k], 12, 208 + k * 11, "#2a2236")
		boton("VENDER" if _vender else "COMPRAR", 244, 212, 66, 18, func(): _comprar(id), false)
	_ox = 0.0
	boton("SALIR", 362, 4, 60, 18, func(): _atras())

func _comprar(id: String) -> void:
	var precio: int = obj(id)[3]
	if _vender:
		if int(j.mochila.get(id, 0)) <= 0:
			return
		j.mochila[id] = int(j.mochila[id]) - 1
		j.dinero += precio / 2
		j.m.sfx("blip", -4.0)
		_avisar("Vendiste %s por $%d." % [obj(id)[0], precio / 2])
		return
	if j.dinero < precio:
		_avisar("No te alcanza el dinero.")
		return
	j.dinero -= precio
	j.dar(id, 1)
	j.m.sfx("aparece", -6.0)
	_avisar("Compraste %s. Tienes %d." % [obj(id)[0], int(j.mochila[id])])

# ---------------------------------------------------------------- PC (caja de ánimas)
func abrir_pc(jugar) -> void:
	abrir(jugar)
	pant = "pc"

func _pc() -> void:
	R(0, 0, 426, 240, "#1a2a3a")
	_ox = 0.0
	caja(8, 6, 200, 20, "dark")
	T("EQUIPO (%d/6)" % j.equipo.size(), 16, 12, "#ffe8a0")
	caja(218, 6, 200, 20, "dark")
	T("CAJA (%d)" % j.caja.size(), 226, 12, "#a8d8ff")
	for i in j.equipo.size():
		var e: Dictionary = j.equipo[i]
		var y: float = 32.0 + i * 30
		caja(8, y, 200, 28)
		var fr := cuadro(e.k, 0.0)
		if fr:
			D(fr, 26, y + 26, 24)
		T("%s  Nv %d" % [_nombre(e.k), int(e.nivel)], 44, y + 6, "#2a2236")
		T("Tocar: guardar en la caja" if j.equipo.size() > 1 else "(debe quedar una)", 44, y + 16, "#8a7a9a")
		var ii: int = i
		Z(8, y, 200, 28, func(): _pc_mover(true, ii))
	for i in mini(7, j.caja.size()):
		var e: Dictionary = j.caja[i]
		var y: float = 32.0 + i * 28
		caja(218, y, 200, 26)
		var fr := cuadro(e.k, 0.0)
		if fr:
			D(fr, 236, y + 24, 22)
		T("%s  Nv %d" % [_nombre(e.k), int(e.nivel)], 254, y + 6, "#2a2236")
		T("Tocar: al equipo" if j.equipo.size() < 6 else "(equipo lleno)", 254, y + 15, "#8a7a9a")
		var ii: int = i
		Z(218, y, 200, 26, func(): _pc_mover(false, ii))
	if j.caja.size() > 7:
		T("… y %d más" % (j.caja.size() - 7), 318, 228, "#a8d8ff", 1)
	boton("SALIR", 362, 218, 56, 18, func(): _atras())

# ---------------------------------------------------------------- altar de quimeras
var _fsel := 0
func abrir_altar(jugar) -> void:
	abrir(jugar)
	pant = "altar"

func _altar() -> void:
	R(0, 0, 426, 240, "#120c22")
	for i in 30:   # polvo de estrellas
		R(fmod(i * 71.0, 426.0), fmod(i * 43.0 + _t * 4.0, 240.0), 1, 1, "#4a3a78")
	_ox = 0.0
	caja(4, 4, 418, 18, "dark")
	T("ALTAR DE QUIMERAS", 12, 9, "#e8d8ff")
	var F: Array = Quimeras.FUSIONES
	for k in F.size():   # lista de recetas
		var f: Dictionary = F[k]
		var y: float = 25.0 + k * 19
		var sel: bool = k == _fsel
		var con := Quimeras.conocida(j, f)
		var ck := Quimeras.revisar(j, f) if con else {}
		var hecha: bool = j.atrapada(f.to)
		R(4, y - 1, 136, 18, "#2a1c48" if sel else "#1a1230")
		if sel:
			R(4, y - 1, 2, 18, "#ffd080")
		D(cuadro(f.to, 0.0), 21, y + 16, 16, Color.WHITE if con else Color(0.16, 0.12, 0.26))
		T(Quimeras.esp(f.to).name if con else "???", 40, y, ("#ffffff" if sel else "#d8c8f0") if con else "#5a4a78")
		var st: String = "Receta oculta" if not con else ("¡Lista!" if ck.lista else ("Creada" if hecha else "Nv %d+" % int(f.lv)))
		T(st, 40, y + 9, ("#80ff90" if int(_t * 3) % 2 else "#50d070") if con and ck.lista else "#7a6a98")
		if hecha:
			T("★", 136, y, "#ffd048", 2)
		if f.has("time"):
			T("☼" if f.time == "day" else "☾", 136, y + 8, "#ffd060" if f.time == "day" else "#a0b0ff", 2)
		var kk := k
		Z(4, y - 1, 136, 18, func():
			_fsel = kk
			_blip())
	# la receta elegida
	var f: Dictionary = F[_fsel]
	var con2 := Quimeras.conocida(j, f)
	var cx := 283.0
	C(cx, 70, 42, Color(0.69, 0.56, 1.0, 0.12 + 0.05 * sin(_t * 2.0)) if con2 else Color(0.3, 0.22, 0.44, 0.2))
	var sombra := Color(0.16, 0.12, 0.26)
	var pa: String = Quimeras.esp(f.a).get("evo", {}).get("to", f.a) if Quimeras.esp(f.a).get("evo") is Dictionary else f.a
	var pb: String = Quimeras.esp(f.b).get("evo", {}).get("to", f.b) if Quimeras.esp(f.b).get("evo") is Dictionary else f.b
	D(cuadro(pa), 196, 96, 40, Color.WHITE if con2 else sombra)
	T("+", 233, 66, "#ffd080", 1)
	D(cuadro(pb), 270, 96, 40, Color.WHITE if con2 else sombra)
	T("→", 314 + fmod(_t * 12.0, 6.0), 66, "#ffd080", 1)
	D(cuadro(f.to), 366, 102, 56, Color.WHITE if con2 else sombra)
	T(Quimeras.esp(pa).name if con2 else "???", 196, 100, "#c8b8e8", 1)
	T(Quimeras.esp(pb).name if con2 else "???", 270, 100, "#c8b8e8", 1)
	caja(166, 114, 252, 96, "dark")
	if not con2:
		T("Inscripción antigua", 174, 120, "#a088d0")
		var ls: Array = partir("«%s»" % f.hint, 236)
		for li in ls.size():
			T(ls[li], 174, 134 + li * 11, "#e8dcc0")
		T("Consigue su catalizador para revelarla.", 174, 194, "#6a5a90")
	else:
		var sp := Quimeras.esp(f.to)
		T(sp.name, 174, 120, "#ffe8a0")
		var tx := 410.0
		for i in range(sp.types.size() - 1, -1, -1):
			var nom: String = String(sp.types[i]).to_upper()
			tx -= ancho(nom) + 6
			R(tx, 119, ancho(nom) + 6, 11, j.TIPO_COL.get(sp.types[i], "#888888"))
			T(nom, tx + 3, 120, "#ffffff")
			tx -= 3
		var ck2 := Quimeras.revisar(j, f)
		for li in ck2.lineas.size():
			var l: Array = ck2.lineas[li]
			var y: float = 134.0 + li * 13
			T("✓" if l[0] else "✗", 176, y, "#80ff90" if l[0] else "#ff8070")
			T(l[1], 188, y + 1, "#e8e0f8" if l[0] else "#a898c0")
		T("%s ×%d" % [Jugar.nombre_objeto(f.item), int(j.mochila.get(f.item, 0))], 174, 214, "#e8d8ff" if int(j.mochila.get(f.item, 0)) > 0 else "#6a5a90")
		if ck2.lista:
			boton("FUSIONAR", 330, 212, 86, 20, func(): _fusionar(f))
		else:
			T("Faltan requisitos", 373, 218, "#5a4a78", 1)
	boton("SALIR", 362, 1, 60, 18, func(): _atras())
	_ox = 53.0

func _fusionar(f: Dictionary) -> void:
	var pa := Quimeras.revisar(j, f)
	var na: String = _nombre(pa.A[0].k)
	var nb: String = ""
	for e in pa.B:
		if e != pa.A[0]:
			nb = _nombre(e.k)
			break
	var nueva := Quimeras.fundir(j, f)
	if nueva.is_empty():
		_blip()
		return
	j.m.sfx("aparece", -2.0)
	j.m.ui.flash(Color("#e8d8ff"), 0.9)
	_avisar("¡%s y %s se fundieron! ¡Nació %s! (Nv %d)" % [na, nb, _nombre(nueva.k), int(nueva.nivel)])

# ---------------------------------------------------------------- taller
var _rsel := 0
func abrir_taller(jugar) -> void:
	abrir(jugar)
	pant = "taller"

func _taller() -> void:
	_hacer_cuero()
	I(_cuero, 0, 0, 426, 240)
	_ox = 53.0
	caja(4, 4, 312, 20, "dark")
	T("TALLER", 14, 10, "#ffe8a0")
	T("Toca una receta para fabricarla", 306, 10, "#c8c0e0", 2)
	var rs: Array = Recoleccion.RECETAS
	for i in rs.size():
		var r: Dictionary = rs[i]
		var y: float = 28.0 + i * 19
		var ok := Recoleccion.puede_hacer(j, r)
		R(8, y, 304, 18, "#fff8e0" if i == _rsel else ("#f4eee2" if i % 2 == 0 else "#ebe4d6"))
		I(icono_obj(r.out), 10, y + 1, 16, 16)
		T("%s ×%d" % [obj(r.out)[0], int(r.qty)], 30, y + 6, "#2a2236" if ok else "#9a90a8")
		if ok:
			T("✓", 306, y + 6, "#3a8a40", 2)
		var nx := 128.0
		var largo := 0
		for k in r.need:
			largo += ancho("%s %d/%d" % [obj(k)[0], int(j.mochila.get(k, 0)), int(r.need[k])]) + 8
		var corto := largo > 168   # no cabe con nombres: ícono y cantidad
		for k in r.need:
			var tiene := int(j.mochila.get(k, 0))
			var tx: String = ("%d/%d" if corto else String(obj(k)[0]) + " %d/%d") % [tiene, int(r.need[k])]
			if corto:
				I(icono_obj(k), nx, y + 3, 12, 12)
				nx += 13
			T(tx, nx, y + 6, "#3a8a40" if tiene >= int(r.need[k]) else "#c04848")
			nx += ancho(tx) + 8
		var ii: int = i
		Z(8, y, 304, 18, func():
			_rsel = ii
			if Recoleccion.fabricar(j, Recoleccion.RECETAS[ii]):
				j.m.sfx("aparece", -6.0)
				_avisar("¡Fabricaste %s ×%d!" % [obj(Recoleccion.RECETAS[ii].out)[0], int(Recoleccion.RECETAS[ii].qty)])
			else:
				_blip()
				_avisar("Te faltan materiales."))
	boton("SALIR", 256, 218, 56, 18, func(): _atras())

# ---------------------------------------------------------------- misiones
# ---------------------------------------------------------------- mapa de la región
var _msel := ""
func P(pts: Array, col) -> void:
	var v := PackedVector2Array()
	for p in pts:
		v.append(Vector2((_ox + p[0]) * S, p[1] * S))
	draw_colored_polygon(v, Color(col))

static var _nube: Texture2D
## nube de niebla: opaca casi hasta el borde y luego se desvanece
static func nube() -> Texture2D:
	if _nube == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_nube = t
	return _nube

## casita del mapa: paredes claras, techo del color del pueblo y una puerta
func _casita(x: float, y: float, techo: Color, seen: bool) -> void:
	R(x - 3, y - 1, 7, 5, "#2a2236")
	R(x - 2, y, 5, 3, "#f4ead4" if seen else "#c8c0d0")
	R(x, y + 1, 1, 2, "#6a4a30")
	P([[x - 5, y], [x + 5, y], [x + 3, y - 4], [x - 3, y - 4]], "#2a2236")
	P([[x - 4, y - 1], [x + 4, y - 1], [x + 2, y - 3], [x - 2, y - 3]], techo)
	R(x - 2, y - 3, 3, 1, techo.lightened(0.35))

func _mapa() -> void:
	var D: Dictionary = Region.D
	var aqui := Region.de(j.mapa)
	if _msel == "" or not D.nodes.has(_msel):
		_msel = aqui if aqui != "" else "pueblo_alba"
	# el dibujo de la región (tools/mapa_region.py); encima, lo que cambia según tu avance
	_ox = 0.0
	I(tex("mapa_region"), 0, 0, 426, 240)
	for i in 26:   # brillos del mar que van y vienen
		var f := sin(_t * 1.6 + i * 2.3)
		if f > 0.55:
			var wx := fmod(i * 71.0 + _t * 3.0, 426.0)
			var wy := float((i * 43) % 240)
			if wx < 60 or wx > 360 or wy > 205 or wy < 12:
				R(wx, wy, 3, 1, Color(0.85, 0.95, 1, (f - 0.55) * 1.6))
	var glow := Constelacion.glow()
	for i in 3:   # sombras de nubes que cruzan despacio
		var cx := fmod(_t * (5.0 + i * 2.0) + i * 160.0, 560.0) - 70.0
		I(glow, cx - 50, 40 + i * 60 - 30, 100, 60, Color(0.05, 0.08, 0.2, 0.13))
	_ox = 53.0
	var V: Dictionary = j.visitados
	var ch1: bool = j.flags.get("chapter1_done", false)
	var lineas_c := []
	for l in D.links:   # caminos: borde oscuro y tierra clara; punteados si no los conoces
		if not (D.nodes.has(l[0]) and D.nodes.has(l[1])) or not Region.visible(j, l[0]) or not Region.visible(j, l[1]):
			continue
		var A: Dictionary = D.nodes[l[0]]
		var B: Dictionary = D.nodes[l[1]]
		var pa := Vector2((_ox + A.x) * S, A.y * S)
		var pb := Vector2((_ox + B.x) * S, B.y * S)
		if V.has(l[0]) or V.has(l[1]):
			draw_line(pa, pb, Color("#5a4428"), 3.2 * S / 2.0)
			lineas_c.append([pa, pb])
		else:
			var n := int(pa.distance_to(pb) / (4.0 * S))
			for q in n:
				if q % 2 == 0:
					draw_line(pa.lerp(pb, float(q) / n), pa.lerp(pb, float(q + 1) / n), Color(0.95, 0.9, 0.75, 0.7), 1.2 * S / 2.0)
	for lc in lineas_c:
		draw_line(lc[0], lc[1], Color("#f4e2a8"), 1.6 * S / 2.0)
	if not ch1:   # lo que falta por descubrir, tapado de niebla (dos capas que se mueven distinto)
		var nubes := []
		for id in D.nodes:
			if not Region.visible(j, id):
				nubes.append([D.nodes[id].x, D.nodes[id].y, 30.0])
		for b in D.geo.BIOMES:
			if b.k in ["volcano", "dusk"]:
				nubes.append([b.x, b.y, b.r * 1.3 + 8.0])
		for capa in 2:
			for i in nubes.size():
				var nb: Array = nubes[i]
				var r: float = nb[2]
				var o := Vector2(sin(_t * (0.3 + capa * 0.2) + i * 1.3) * 5.0, cos(_t * 0.25 + i + capa) * 3.0)
				I(nube(), nb[0] - r + o.x, nb[1] - r * 0.75 + o.y, r * 2, r * 1.5, Color(0.88, 0.9, 0.97, 0.8 if capa == 0 else 0.45))
	for id in D.nodes:   # lugares
		if not Region.visible(j, id):
			continue
		var nd: Dictionary = D.nodes[id]
		var seen: bool = V.has(id)
		var x: float = nd.x
		var y: float = nd.y
		match nd.kind:
			"town":
				var techo := Color(D.geo.ROOFS.get(id, "#e85848")) if seen else Color("#8a8098")
				R(x - 7, y + 3, 15, 2, Color(0, 0, 0, 0.28))
				_casita(x - 3, y - 1, techo.darkened(0.15), seen)
				_casita(x + 3, y + 1, techo, seen)
			"cave":
				P([[x - 7, y + 4], [x - 4, y - 4], [x + 1, y - 6], [x + 6, y - 2], [x + 7, y + 4]], "#2a2230")
				P([[x - 6, y + 3], [x - 3, y - 3], [x + 1, y - 5], [x + 5, y - 2], [x + 6, y + 3]], "#8a7a6a" if seen else "#7a7488")
				P([[x - 3, y + 3], [x - 2, y - 1], [x + 2, y - 1], [x + 3, y + 3]], "#140e18")
			"tower":
				R(x - 4, y + 4, 9, 2, Color(0, 0, 0, 0.28))
				R(x - 3, y - 6, 6, 11, "#1e1628")
				R(x - 2, y - 5, 4, 10, "#6a4a90" if seen else "#7a7488")
				P([[x - 4, y - 6], [x, y - 13], [x + 4, y - 6]], "#1e1628")
				P([[x - 3, y - 7], [x, y - 12], [x + 3, y - 7]], "#9a6ac0" if seen else "#8a8098")
				R(x - 1, y - 3, 2, 2, "#ffe080" if int(_t * 2.0) % 2 == 0 else "#c0a040")
			"forest":
				C(x, y, 4, "#1e4a24")
				C(x, y, 3, "#5ab048" if seen else "#8a9a8a")
			_:
				C(x, y, 3, "#2a2236")
				C(x, y, 2, "#f8d048" if seen else "#c8c0a0")
		var idd: String = id
		Z(x - 10, y - 10, 20, 20, func():
			_msel = idd
			_blip())
	var sn: Dictionary = D.nodes[_msel]   # el lugar elegido: anillo dorado que late
	var rr := 9.0 + sin(_t * 5.0) * 1.2
	draw_arc(Vector2((_ox + sn.x) * S, sn.y * S), (rr + 0.6) * S, 0, TAU, 40, Color("#2a2236"), 1.4 * S)
	draw_arc(Vector2((_ox + sn.x) * S, sn.y * S), rr * S, 0, TAU, 40, Color("#ffd048"), 0.9 * S)
	if aqui != "" and D.nodes.has(aqui):   # tú estás aquí: alfiler rojo que rebota
		var h: Dictionary = D.nodes[aqui]
		var bob := absf(sin(_t * 4.0)) * -3.0
		R(h.x - 2, h.y - 2, 5, 1, Color(0, 0, 0, 0.3))
		P([[h.x, h.y - 5 + bob], [h.x - 3, h.y - 11 + bob], [h.x + 3, h.y - 11 + bob]], "#2a1018")
		C(h.x, h.y - 12 + bob, 4, "#2a1018")
		C(h.x, h.y - 12 + bob, 3, "#ff4848")
		C(h.x - 1, h.y - 13 + bob, 1, "#ffb0a0")
		P([[h.x, h.y - 6 + bob], [h.x - 2, h.y - 10 + bob], [h.x + 2, h.y - 10 + bob]], "#ff4848")
	# cuadro con el lugar elegido
	var sel: Dictionary = D.nodes[_msel]
	var nom: String = Arte.json("res://datos/mapas/%s.json" % _msel).get("nombre", _msel)
	caja(4, 4, 312, 20, "dark")
	T("MAPA DE LA REGIÓN", 14, 10, "#ffffff")
	var dl: Array = partir(String(sel.get("desc", "")) if V.has(_msel) else "Todavía no has estado aquí.", 238)
	var bh := 20.0 + dl.size() * 11
	caja(4, 236 - bh, 250, bh, "dark")
	T(nom if V.has(_msel) else "???", 10, 240 - bh, "#ffd048")
	for li in dl.size():
		T(dl[li], 10, 252 - bh + li * 11, "#d8d0e8")
	if sel.kind == "town":
		boton("VIAJAR", 258, 212, 58, 18, func():
			var porq := Region.por_que_no(j, _msel)
			if porq != "":
				_avisar(porq)
				_blip()
				return
			j._tras_menu = "viajar:" + _msel
			_cerrar())
	_ox = 0.0
	boton("VOLVER", 362, 1, 60, 18, func(): _atras())
	_ox = 53.0

# ---------------------------------------------------------------- códice
var _csel := 0
var _cpag := 0
static var ESPECIES: Array = Jugar._js("species_list")
func _codice() -> void:
	R(0, 0, 426, 240, "#2a2040")
	_ox = 53.0
	var vistas := 0
	var atrap := 0
	for sp in ESPECIES:
		if j.atrapada(sp.key):
			atrap += 1
			vistas += 1
		elif j.vistos.has(sp.key):
			vistas += 1
	caja(4, 4, 312, 20, "dark")
	T("CÓDICE", 14, 10, "#ffffff")
	T("Vistas %d · Atrapadas %d · de %d" % [vistas, atrap, ESPECIES.size()], 306, 10, "#c8c0e0", 2)
	# cuadrícula de 5 x 3, por páginas
	var por := 15
	var pags := int(ceil(ESPECIES.size() / float(por)))
	for i in por:
		var idx := _cpag * por + i
		if idx >= ESPECIES.size():
			break
		var sp: Dictionary = ESPECIES[idx]
		var x: float = 130.0 + (i % 5) * 37
		var y: float = 30.0 + int(i / 5) * 56
		var at: bool = j.atrapada(sp.key)
		var vi: bool = at or j.vistos.has(sp.key)
		R(x - 1, y - 1, 37, 54, "#ffd048" if idx == _csel else "#3a3058")
		R(x + 1, y + 1, 33, 50, "#f4eee2" if vi else "#241c34")
		if vi:
			D(cuadro(sp.key, 0.0), x + 17.5, y + 38, 30)
		else:
			D(cuadro(sp.key, 0.0), x + 17.5, y + 38, 30, Color(0, 0, 0, 0.55))   # solo la silueta
		T("%03d" % int(sp.id), x + 3, y + 40, "#6a5a7a" if vi else "#6a6288")
		if at:
			C(x + 29, y + 45, 3, "#e84848")
		var ii := idx
		Z(x, y, 35, 52, func():
			_csel = ii
			_blip())
	if pags > 1:
		boton("▲", 316 - 28, 198, 24, 16, func():
			_cpag = posmod(_cpag - 1, pags)
			_csel = _cpag * por
			_blip(), false)
		boton("▼", 316 - 28, 218, 24, 16, func():
			_cpag = (_cpag + 1) % pags
			_csel = _cpag * por
			_blip(), false)
		T("%d/%d" % [_cpag + 1, pags], 248, 206, "#c8c0e0", 1)
	# ficha de la elegida
	var e: Dictionary = ESPECIES[clampi(_csel, 0, ESPECIES.size() - 1)]
	var at2: bool = j.atrapada(e.key)
	var vi2: bool = at2 or j.vistos.has(e.key)
	caja(4, 28, 122, 206, "dark")
	R(8, 32, 114, 74, "#fdfaf2")
	D(cuadro(e.key), 65, 100, 64, Color.WHITE if vi2 else Color(0, 0, 0, 0.6))
	T("N.º %03d" % int(e.id), 10, 110, "#8a82a8")
	T(e.name if vi2 else "???", 10, 121, "#ffffff")
	if vi2:
		var tx := 10.0
		for tp in e.types:
			var nom: String = String(tp).to_upper()
			R(tx, 133, ancho(nom) + 6, 11, j.TIPO_COL.get(tp, "#888888"))
			T(nom, tx + 3, 134, "#ffffff")
			tx += ancho(nom) + 9
	var lineas: Array = partir(e.desc if at2 else ("La viste en combate. Atrápala para saber más." if vi2 else "Todavía no la has visto."), 112)
	for li in mini(lineas.size(), 6):
		T(lineas[li], 10, 150 + li * 11, "#d8d0e8")
	T("ATRAPADA" if at2 else ("VISTA" if vi2 else ""), 10, 218, "#ff9090" if at2 else "#a098c0")
	_ox = 0.0
	boton("VOLVER", 362, 1, 60, 18, func(): _atras())
	_ox = 53.0

var _qpag := 0
func _misiones() -> void:
	_fondo_cuadros("#2a2040", "#30264a")
	_ox = 53.0
	caja(4, 4, 312, 20, "dark")
	T("MISIONES", 14, 10, "#ffe8a0")
	var hechas := Misiones.LISTA.filter(func(q): return Misiones.estado(j, q) == "done").size()
	T("Completadas %d/%d" % [hechas, Misiones.LISTA.size()], 306, 10, "#a8a0c8", 2)
	var L := Misiones.activas(j)
	if L.is_empty():
		caja(40, 80, 240, 56, "dark")
		T("No tienes misiones en curso.", 160, 90, "#e8e0f8", 1)
		T("Busca a quien tenga un «!» sobre la cabeza,", 160, 106, "#a8a0c8", 1)
		T("o mira el tablón de los Centros Ánima.", 160, 118, "#a8a0c8", 1)
	var por_pag := 3
	var pags := maxi(1, ceili(L.size() / float(por_pag)))
	_qpag = clampi(_qpag, 0, pags - 1)
	for r in mini(por_pag, L.size() - _qpag * por_pag):
		var q: Dictionary = L[_qpag * por_pag + r]
		var y: float = 29.0 + r * 60
		var ok := Misiones.cumplida(j, q)
		caja(8, y, 304, 56, "light")
		R(10, y + 2, 3, 52, "#50c070" if ok else "#e0a030")
		T(q.title, 18, y + 5, "#2a2236")
		var prog := Misiones.texto_progreso(j, q)
		T(prog, 304, y + 5, "#3a8a40" if ok else "#8a6a30", 2)
		var tx: String = ("¡Listo! Vuelve con %s." % Misiones.QUIEN.get(q.giver, "quien lo pidió")) if ok else q.text
		var ls := partir(tx, 280)
		for i in mini(2, ls.size()):
			T(ls[i], 18, y + 15 + i * 9, "#3a8a40" if ok else "#4a4058")
		# barra de avance (las de «lleva tal cosa» se miden con lo que tienes en la mochila)
		var f := 1.0 if ok else 0.0
		if not ok and q.has("prog"):
			var pr := Misiones.progreso(j, q)
			f = float(pr[0]) / maxf(1.0, pr[1])
		elif not ok and q.has("deliver"):
			var tot := 0.0
			var ten := 0.0
			for k in q.deliver:
				tot += int(q.deliver[k])
				ten += mini(int(q.deliver[k]), int(j.mochila.get(k, 0)))
			f = ten / maxf(1.0, tot)
		barra(18, y + 48, 110, 3, f, "#50c070" if ok else "#e0a030", "#d8ccb4")
		T("Pide: %s" % Misiones.QUIEN.get(q.giver, "Vecino"), 304, y + 45, "#8a7a9a", 2)
		var rw: Dictionary = q.get("reward", {})
		var premio: Array = []
		if rw.has("money"):
			premio.append("$%d" % int(rw.money))
		for k in rw.get("items", {}):
			premio.append("%s ×%d" % [Jugar.nombre_objeto(k), int(rw.items[k])])
		if not premio.is_empty():
			T("Premio: " + ", ".join(premio), 18, y + 35, "#a07020")
	if pags > 1:
		T("%d/%d" % [_qpag + 1, pags], 160, 214, "#c8c0e0", 1)
		boton("◀", 110, 210, 24, 16, func(): _qpag = posmod(_qpag - 1, pags))
		boton("▶", 186, 210, 24, 16, func(): _qpag = posmod(_qpag + 1, pags))
	boton("VOLVER", 256, 216, 56, 18, func(): _atras())

# ---------------------------------------------------------------- equipamiento del entrenador
var _gsel := -1      # pieza elegida: 0..5 ranura puesta, 100+ i de la bolsa
var _gfil := 0       # primera fila visible de la bolsa
const GFILAS := 9
func _gpieza():
	if _gsel >= 100:
		return j.gear.bolsa[_gsel - 100] if _gsel - 100 < j.gear.bolsa.size() else null
	if _gsel >= 0:
		return j.gear.eq.get(Botin.RANURAS[_gsel].k)
	return null

func _gear() -> void:
	R(0, 0, 426, 240, "#221a30")
	_ox = 0.0
	# ranuras (izquierda)
	caja(6, 4, 150, 18, "dark")
	T("EQUIPO DEL ENTRENADOR", 12, 9, "#ffe8a0")
	for i in Botin.RANURAS.size():
		var sl: Dictionary = Botin.RANURAS[i]
		var y: float = 25.0 + i * 23
		var it = j.gear.eq.get(sl.k)
		caja(6, y, 150, 21, "light" if _gsel != i else "dark")
		T(sl.name, 11, y + 1.5, "#8a7a9a" if _gsel != i else "#c8b8e8")
		if it:
			T(Botin.nombre(it), 11, y + 11, Botin.color(it).darkened(0.35) if _gsel != i else Botin.color(it))
		else:
			T("vacío", 11, y + 11, "#b0a8c0")
		var ii: int = i
		Z(6, y, 150, 21, func():
			_blip()
			_gsel = ii
			if j.gear.eq.has(Botin.RANURAS[ii].k):
				_popup_tit = ""
				_popup_pos = Vector2(160, y)
				_popup = [["QUITAR", func(): _gquitar(ii)], ["CANCELAR", func(): _popup = []]])
	# totales
	var t := Botin.totales(j.gear.eq)
	var lin: Array = []
	for k in ["atk", "esp", "def", "hp", "vel", "crit", "cd", "syn", "exp", "botin"]:
		if t.has(k):
			lin.append(Botin.texto({"k": k, "v": t[k]}))
	for k in t.tipo:
		lin.append(Botin.texto({"k": "tipo", "t": k, "v": t.tipo[k]}))
	for u in t.uniq:
		lin.append("★ " + u.capitalize())
	caja(6, 165, 150, 71, "dark")
	T("Para todas tus ánimas:", 11, 169, "#ffd048")
	for i in mini(lin.size(), 10):
		T(lin[i], 11 + (i % 2) * 72, 180 + (i / 2) * 11, "#e8e0f8")
	if lin.is_empty():
		T("Nada equipado todavía.", 11, 181, "#a898c0")
	# bolsa (derecha)
	var b: Array = j.gear.bolsa
	caja(162, 4, 258, 18, "dark")
	T("BOLSA %d/%d" % [b.size(), Botin.MAX_BOLSA], 168, 9, "#a8d8ff")
	T("Fragmentos: %d" % int(j.gear.frag), 414, 9, "#ffd048", 2)
	_gfil = clampi(_gfil, 0, maxi(0, b.size() - GFILAS))
	for r in mini(GFILAS, b.size() - _gfil):
		var i := _gfil + r
		var it: Dictionary = b[i]
		var y: float = 26.0 + r * 15
		var sel := _gsel == 100 + i
		R(162, y, 258, 14, "#fff8e0" if sel else ("#f4eee2" if r % 2 == 0 else "#ebe4d6"))
		R(162, y, 3, 14, Botin.color(it))
		T(Botin.nombre(it), 168, y + 3, Botin.color(it).darkened(0.45))
		var dif := Botin.puntaje(it) - Botin.puntaje(j.gear.eq.get(it.slot))
		T(("+%d" % dif) if dif > 0 else (str(dif) if dif < 0 else "="), 414, y + 3, "#2a9a40" if dif > 0 else ("#c04040" if dif < 0 else "#8a7a9a"), 2)
		var ii: int = i
		Z(162, y, 258, 14, func():
			_blip()
			_gsel = 100 + ii
			var rz: Dictionary = Botin.RAREZA[int(j.gear.bolsa[ii].rar)]
			_popup_tit = ""
			_popup_pos = Vector2(250, 30 + mini(r, 5) * 15)
			_popup = [["EQUIPAR", func(): _gequipar(ii)], ["REFORJAR (%d frag.)" % int(rz.reforge), func(): _greforjar(ii)],
				["DESMONTAR (+%d frag.)" % int(rz.frag), func(): _gdesmontar(ii)], ["CANCELAR", func(): _popup = []]])
	if b.is_empty():
		T("Los rivales a veces sueltan piezas. Los alfas y los jefes, casi siempre.", 168, 32, "#c8b8e8")
	if _gfil > 0:
		boton("▲", 392, 24 + GFILAS * 15, 26, 12, func(): _gfil -= GFILAS)
	if _gfil + GFILAS < b.size():
		boton("▼", 364, 24 + GFILAS * 15, 26, 12, func(): _gfil += GFILAS)
	# detalle de la pieza elegida
	var p = _gpieza()
	caja(162, 166, 258, 52, "light")
	if p:
		var rz: Dictionary = Botin.RAREZA[int(p.rar)]
		T(Botin.nombre(p), 168, 170, Botin.color(p).darkened(0.4))
		T("%s · %s · Nv %d" % [rz.name, Botin.RANURAS.filter(func(x): return x.k == p.slot)[0].name, int(p.lv)], 414, 170, "#8a7a9a", 2)
		var ef := [Botin.texto(p.base)]
		for a in p.aff:
			ef.append(Botin.texto(a))
		T("  ".join(ef), 168, 181, "#2a2236")
		var u := Botin.unico(p)
		if not u.is_empty():
			var ls := partir(u.desc, 244)
			for i in mini(2, ls.size()):
				T(ls[i], 168, 192 + i * 10, "#a05a10")
	else:
		var lh := partir("Toca una pieza para verla, equiparla, reforjarla o desmontarla.", 244)
		for i in lh.size():
			T(lh[i], 168, 176 + i * 10, "#8a7a9a")
	boton("SALIR", 362, 220, 56, 16, func(): _atras())

func _gequipar(i: int) -> void:
	_popup = []
	var it: Dictionary = j.gear.bolsa[i]
	j.gear.bolsa.remove_at(i)
	if j.gear.eq.has(it.slot):
		j.gear.bolsa.append(j.gear.eq[it.slot])
	j.gear.eq[it.slot] = it
	for s2 in Botin.RANURAS.size():
		if Botin.RANURAS[s2].k == it.slot:
			_gsel = s2
	j.m.sfx("aparece", -6.0)
	_avisar("Te equipas %s." % Botin.nombre(it))

func _gquitar(s2: int) -> void:
	_popup = []
	var k: String = Botin.RANURAS[s2].k
	if j.gear.bolsa.size() >= Botin.MAX_BOLSA:
		_avisar("La bolsa está llena.")
		return
	j.gear.bolsa.append(j.gear.eq[k])
	j.gear.eq.erase(k)
	_gsel = -1

func _greforjar(i: int) -> void:
	_popup = []
	var it: Dictionary = j.gear.bolsa[i]
	var rz: Dictionary = Botin.RAREZA[int(it.rar)]
	if int(rz.affixes) == 0:
		_avisar("Las piezas comunes no tienen efectos que reforjar.")
	elif int(j.gear.frag) < int(rz.reforge):
		_avisar("Necesitas %d fragmentos (tienes %d)." % [int(rz.reforge), int(j.gear.frag)])
	else:
		j.gear.frag = int(j.gear.frag) - int(rz.reforge)
		Botin.reforjar(it)
		j.m.sfx("aparece", -6.0)
		_avisar("¡Reforjada! Ahora es %s." % Botin.nombre(it))

func _gdesmontar(i: int) -> void:
	_popup = []
	var it: Dictionary = j.gear.bolsa[i]
	var f := int(Botin.RAREZA[int(it.rar)].frag)
	j.gear.bolsa.remove_at(i)
	j.gear.frag = int(j.gear.frag) + f
	_gsel = -1
	j.m.sfx("blip", -6.0)
	_avisar("Desmontaste %s: +%d fragmentos." % [Botin.nombre(it), f])

func _pc_mover(del_equipo: bool, i: int) -> void:
	j.guardar_lider()
	if del_equipo:
		if j.equipo.size() <= 1:
			_avisar("Tu equipo necesita al menos un ánima.")
			return
		var e: Dictionary = j.equipo[i]
		j.equipo.remove_at(i)
		e.hp = -1
		j.caja.append(e)
		if i == 0:
			j.poner_primero_forzado()
		_avisar("%s se guardó en la caja." % _nombre(e.k))
	else:
		if j.equipo.size() >= 6:
			_avisar("Tu equipo está lleno.")
			return
		var e: Dictionary = j.caja[i]
		j.caja.remove_at(i)
		j.equipo.append(e)
		_avisar("%s se une al equipo." % _nombre(e.k))
	j.m.sfx("blip", -5.0)

# ---------------------------------------------------------------- ficha de entrenador
func _tarjeta() -> void:
	R(0, 0, 426, 240, Color(0.02, 0.02, 0.05, 0.55))
	_ox = 53.0
	caja(14, 18, 292, 204)
	R(18, 22, 284, 20, "#4a78d8")
	R(18, 41, 284, 1, "#2a4a98")
	T("FICHA DE ENTRENADOR", 26, 28, "#ffffff", 0, "#2a4a98")
	T("ID 44021", 294, 28, "#d0e0ff", 2)
	R(222, 50, 74, 84, "#e8eef8")
	R(222, 50, 74, 1, "#c8d4e8")
	C(259, 104, 26, "#d0dcf0")
	var pf: Array = Arte.frames("gente", "player", "reposo", "frente")
	if not pf.is_empty():
		D(pf[0], 259, 132, 74)
	var vistos := {}
	for e in j.equipo:
		vistos[e.k] = true
	var seg := int(Time.get_ticks_msec() / 1000)
	var filas := [["Nombre", "Alex"], ["Dinero", "$%d" % j.dinero], ["Códice", "%d capturados" % vistos.size()],
		["Tiempo", "%d:%02d" % [seg / 3600, (seg / 60) % 60]], ["Estilo", "Novato"]]
	for k in filas.size():
		var y := 52.0 + k * 16
		if k % 2 == 0:
			R(20, y - 3, 196, 14, "#efe8d8")
		T(filas[k][0], 26, y, "#5a5068")
		T(filas[k][1], 96, y, "#7a4ab8" if k == 4 else "#2a2236")
	T("MEDALLAS", 26, 140, "#5a5068")
	var med := [["med_raiz", "Raíz"], ["med_pena", "Peña"], ["med_oleaje", "Oleaje"], ["med_ascua", "Ascua"], ["med_cefiro", "Céfiro"], ["med_aurora", "Aurora"]]
	for k in med.size():
		var x := 26.0 + k * 46
		var tiene: bool = k < j.medallas()
		I(tex(med[k][0]), x + 4, 152, 32, 32, Color.WHITE if tiene else Color(0.5, 0.48, 0.62, 0.45))
		T(med[k][1], x + 20, 190, "#2a2236" if tiene else "#a098b8", 1)
	boton("CERRAR", 128, 200, 64, 18, func(): _atras(), false)

# ---------------------------------------------------------------- ventanita de opciones
func _dibujar_popup() -> void:
	_ox = 0.0
	Z(0, 0, 426, 240, func(): _popup = [])   # tocar fuera la cierra
	var w := 0.0
	for o in _popup:
		w = maxf(w, ancho(o[0]))
	w += 26.0
	var x := minf(_popup_pos.x, 426.0 - w - 4.0)
	var y := _popup_pos.y
	var h := 8.0 + _popup.size() * 17.0
	if _popup_tit != "":
		var tw := ancho(_popup_tit) + 16.0
		var tx := minf(x, 426.0 - tw - 4.0)
		caja(tx, y - 22, tw, 18, "dark")
		T(_popup_tit, tx + 8, y - 17, "#ffe8a0")
	caja(x, y, w, h)
	for i in _popup.size():
		var yy := y + 4 + i * 17
		var f: Callable = _popup[i][1]
		if i > 0:
			R(x + 6, yy, w - 12, 1, "#e0d4bc")
		T(_popup[i][0], x + 12, yy + 5, "#2a2236")
		Z(x, yy, w, 17, f)
