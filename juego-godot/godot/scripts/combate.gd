class_name Combate
extends Node
## Combate en tiempo real, como en Ánima: las ánimas se mueven libres dentro del anillo
## (se rodean, buscan su distancia, se apartan), los ataques tienen recarga, los disparos
## siguen al rival y se pueden esquivar. El guion (main.gd) decide qué ataque sale y cuándo;
## el movimiento entre ataques lo resuelve esta simulación cuadro a cuadro.

var m                      # main.gd (fx, fx3, ui, sfx, hit_actor…)
var F := {}                # nombre -> luchador
var on := false
var c := Vector2.ZERO      # centro del anillo (px)
var rx := 150.0
var ry := 54.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 5

func add(name: String, a: Actor, opp: String, pref: float, spd: float) -> Dictionary:
	var f := {"name": name, "a": a, "opp": opp, "pref": pref, "spd": spd, "vel": Vector2.ZERO,
		"strafe": 1.0 if name == "ignito" else -1.0, "flip": rng.randf_range(1.2, 2.4),
		"busy": 0.0, "dodge": 0.0, "dv": Vector2.ZERO, "gh": 0.0, "down": false}
	F[name] = f
	return f

func _process(dt: float) -> void:
	if not on:
		return
	for f in F.values():
		var a: Actor = f.a
		if f.down or a.faded:
			continue
		var o: Dictionary = F[f.opp]
		var to_o: Vector2 = o.a.position - a.position
		# esquiva: salto rápido de lado con estela
		if f.dodge > 0.0:
			f.dodge -= dt
			a.position += f.dv * dt
			f.gh -= dt
			if f.gh <= 0.0:
				f.gh = 0.035
				m.fx.ghost(a, a.current_texture(), a.anchor, a.px_scale)
			a.position = clamp_in(a.position)
			continue
		f.busy -= dt
		if f.busy > 0.0:
			a.position = clamp_in(a.position + f.vel * Vector2(1, 0.65) * dt)
			f.vel *= exp(-7.0 * dt)
			continue
		# moverse: acercarse/alejarse hasta su distancia preferida y rodear al rival
		f.flip -= dt
		if f.flip <= 0.0:
			f.flip = rng.randf_range(1.4, 2.8)
			f.strafe = -f.strafe
		var g := Vector2(to_o.x, to_o.y * 1.6)          # en el suelo (el eje y está aplastado)
		var dist := g.length()
		var dir := g / maxf(dist, 1.0)
		var want: Vector2 = dir * clampf((dist - f.pref) * 2.2, -f.spd, f.spd) + dir.orthogonal() * f.strafe * f.spd * 0.55
		# no salirse del anillo: empujón hacia el centro cerca del borde
		var e := (a.position - c) / Vector2(rx, ry)
		if e.length() > 0.8:
			want -= Vector2(e.x, e.y * 1.6).normalized() * f.spd * (e.length() - 0.8) * 4.0
		want = want.limit_length(f.spd)
		f.vel = f.vel.lerp(want, 1.0 - exp(-4.0 * dt))
		a.position = clamp_in(a.position + f.vel * Vector2(1, 0.65) * dt)
		a.view = "lado" if to_o.x > 0 else "izq"
		if not a.once:
			if f.vel.length() > 26.0:
				if a.action != "correr":
					a.play("correr", false, 12.0)
				a.fps = 7.0 + f.vel.length() / 14.0
			elif a.action != "reposo":
				a.play("reposo")

func clamp_in(p: Vector2) -> Vector2:
	var e := (p - c) / Vector2(rx - 14, ry - 6)
	if e.length() > 1.0:
		e = e.normalized()
		return c + e * Vector2(rx - 14, ry - 6)
	return p

func face(f: Dictionary) -> void:
	var o: Dictionary = F[f.opp]
	f.a.view = "lado" if o.a.position.x > f.a.position.x else "izq"

# ---------------------------------------------------------------- acciones
func dodge(f: Dictionary, side := 1.0, dur := 0.24) -> void:
	var o: Dictionary = F[f.opp]
	var d: Vector2 = (f.a.position - o.a.position)
	d = Vector2(d.x, d.y * 1.6).normalized().orthogonal() * side
	f.dv = Vector2(d.x, d.y * 0.65) * 300.0
	f.dodge = dur
	f.vel = Vector2.ZERO
	m.sfx("esquivar", -6.0)
	m.fx3.polvo(f.a, 4)

## Carrera directa hacia el rival y golpe cuerpo a cuerpo.
func dash_to(f: Dictionary, gap := 26.0, spd := 300.0) -> void:
	var a: Actor = f.a
	var o: Dictionary = F[f.opp]
	f.busy = 9.0
	a.play("correr", false, 18.0)
	while true:
		var d: Vector2 = o.a.position - a.position
		face(f)
		if absf(d.x) < gap and absf(d.y) < 10.0:
			break
		var step := spd * get_process_delta_time()
		var tgt: Vector2 = o.a.position + Vector2(-gap if d.x > 0 else gap, 0)
		a.position = a.position.move_toward(tgt, step)
		f.gh -= get_process_delta_time()
		if f.gh <= 0.0:
			f.gh = 0.05
			m.fx.ghost(a, a.current_texture(), a.anchor, a.px_scale, Color(1.0, 0.7, 0.4, 0.45))
		await Engine.get_main_loop().process_frame
	f.vel = Vector2.ZERO

func knock(f: Dictionary, from: Dictionary, power := 220.0, stun := 0.35) -> void:
	var d: Vector2 = (f.a.position - from.a.position)
	d.y *= 1.6
	f.vel = d.normalized() * power
	f.busy = stun

func release(f: Dictionary, t := 0.0) -> void:
	f.busy = t
