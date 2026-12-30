# Ánimas (criaturas) para la prueba: Ignito (zorro de fuego) y Burbujo (ajolote de agua).
# Uso: python animas.py [ignito|burbujo ...] -> godot/arte/animas/<k>/<accion>_<vista>_<n>.png
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
import kit
from kit import mat, ball, box, cyl, capsule, empty
from mathutils import Euler, Vector

OUT = os.path.join(os.path.dirname(__file__), '..', 'godot', 'arte', 'animas')
VIEWS = {'frente': 0.0, 'lado': math.pi / 2, 'espalda': math.pi, 'izq': -math.pi / 2}

def ignito():
    R = {}
    root = empty('root'); body = empty('body', (0, 0, 0.46), root)
    o = mat('naranja', '#f08a2c'); c = mat('crema', '#fbe3bc'); d = mat('pardo', '#5a2e1e')
    k = mat('ojo', '#1a1018'); fl = mat('llama', '#ffcc40', emit=True); fl2 = mat('llama2', '#ff7a20', emit=True)
    ball('torso', 0.3, o, loc=(0, 0.02, 0.02), scale=(0.82, 1.28, 0.86), parent=body)
    ball('pecho', 0.2, c, loc=(0, -0.27, -0.02), scale=(1, 0.8, 1.1), parent=body)
    for s, sd in ((-1, 'L'), (1, 'R')):
        for fb, y in (('F', -0.24), ('B', 0.25)):
            leg = capsule('leg' + fb + sd, 0.075, 0.26, d if fb == 'F' else o, parent=body, loc=(0.15 * s, y, -0.06))
            ball('paw' + fb + sd, 0.085, d, loc=(0, -0.03, -0.3), scale=(1, 1.3, 0.7), parent=leg)
            R['leg' + fb + sd] = leg
    head = empty('head', (0, -0.36, 0.3), body); R['head'] = head
    ball('craneo', 0.29, o, loc=(0, -0.04, 0.05), scale=(1.05, 1, 0.95), parent=head)
    ball('mejillaL', 0.13, c, loc=(-0.16, -0.18, -0.05), parent=head)
    ball('mejillaR', 0.13, c, loc=(0.16, -0.18, -0.05), parent=head)
    ball('hocico', 0.13, c, loc=(0, -0.3, -0.06), scale=(0.9, 1.25, 0.75), parent=head)
    ball('nariz', 0.045, k, loc=(0, -0.45, -0.02), parent=head, seg=10)
    eyes = empty('eyes', (0, 0, 0), head); R['eyes'] = eyes
    for s in (-1, 1):
        ball('ojo%d' % s, 1, k, loc=(0.12 * s, -0.29, 0.08), scale=(0.05, 0.035, 0.075), parent=eyes, seg=10)
        ear = empty('oreja%d' % s, (0.15 * s, 0.0, 0.25), head); ear.rotation_euler = Euler((-0.15, 0.35 * s, 0))
        cyl('or%d' % s, 0.105, 0.3, o, loc=(0, 0, 0.12), r2=0.0, parent=ear, seg=12)
        cyl('ort%d' % s, 0.045, 0.1, d, loc=(0, 0, 0.24), r2=0.0, parent=ear, seg=8)
    tail = empty('cola', (0, 0.36, 0.08), body); R['tail'] = tail
    seg = tail; pts = []
    for i, (r, col) in enumerate(((0.11, o), (0.15, o), (0.18, o), (0.17, c), (0.13, c))):
        nxt = empty('cs%d' % i, (0, 0.13 if i else 0.0, 0.1 if i else 0.0), seg)
        nxt.rotation_euler = Euler((0.38 if i else 0.2, 0, 0))
        ball('cb%d' % i, r, col, loc=(0, 0, 0), parent=nxt, seg=14)
        pts.append(nxt); seg = nxt
    flame = empty('llama', (0, 0.02, 0.1), seg); flame.rotation_euler = Euler((-1.62, 0, 0)); R['flame'] = flame
    fl3 = mat('llama3', '#e8401a', emit=True)
    ball('llb', 0.2, fl3, loc=(0, 0.02, 0.0), scale=(1, 1, 0.8), parent=flame, seg=12)
    cyl('ll1', 0.2, 0.5, fl2, loc=(0, 0.02, 0.22), r2=0.0, parent=flame, seg=12)
    cyl('ll2', 0.12, 0.36, fl, loc=(0, -0.04, 0.18), r2=0.0, parent=flame, seg=10)
    for s2 in (-1, 1):
        cyl('llx%d' % s2, 0.08, 0.28, fl2, loc=(0.12 * s2, 0.04, 0.14), rot=(0, 0.5 * s2, 0), r2=0.0, parent=flame, seg=8)
    R.update(root=root, body=body, tailsegs=pts)
    return R

def burbujo():
    R = {}
    root = empty('root'); body = empty('body', (0, 0, 0.3), root)
    b = mat('azul', '#5a9ee0'); b2 = mat('azulclaro', '#a8d4f4'); p = mat('rosa', '#f39ac6')
    k = mat('ojo', '#1a1430'); w = mat('brillo', '#ffffff')
    ball('torso', 0.3, b, loc=(0, 0.08, 0.0), scale=(0.95, 1.3, 0.78), parent=body)
    ball('panza', 0.24, b2, loc=(0, -0.05, -0.08), scale=(0.9, 1.2, 0.6), parent=body)
    for s, sd in ((-1, 'L'), (1, 'R')):
        for fb, y in (('F', -0.15), ('B', 0.3)):
            leg = capsule('leg' + fb + sd, 0.065, 0.12, b, parent=body, loc=(0.22 * s, y, -0.08))
            leg.rotation_euler = Euler((0, 0.5 * s, 0))
            ball('pata' + fb + sd, 0.075, b2, loc=(0, -0.02, -0.16), scale=(1.2, 1.2, 0.6), parent=leg)
            R['leg' + fb + sd] = leg
    head = empty('head', (0, -0.36, 0.2), body); R['head'] = head
    ball('craneo', 0.37, b, loc=(0, -0.02, 0.02), scale=(1.18, 0.95, 0.86), parent=head)
    ball('cara', 0.22, b2, loc=(0, -0.2, -0.08), scale=(1.3, 0.6, 0.55), parent=head)
    eyes = empty('eyes', (0, 0, 0), head); R['eyes'] = eyes
    for s in (-1, 1):
        ball('ojo%d' % s, 1, k, loc=(0.19 * s, -0.32, 0.05), scale=(0.06, 0.04, 0.075), parent=eyes, seg=10)
        ball('br%d' % s, 1, w, loc=(0.2 * s, -0.355, 0.07), scale=(0.022, 0.012, 0.022), parent=eyes, seg=8)
        for i, (a, l) in enumerate(((0.55, 0.26), (0.05, 0.3), (-0.45, 0.24))):
            g = empty('agalla%d%d' % (s, i), (0.34 * s, 0.05, 0.12 + 0.06 * i), head)
            g.rotation_euler = Euler((0, (0.9 + a) * -s if s < 0 else (0.9 + a) * -s, 0))
            g.rotation_euler = Euler((0.3, (1.0 + a * 1.2) * s, 0))
            cyl('ag%d%d' % (s, i), 0.065, l * 1.2, p, loc=(0, 0, l / 2), r2=0.025, parent=g, seg=8)
            ball('agp%d%d' % (s, i), 0.055, p, loc=(0, 0, l * 1.2), parent=g, seg=8)
            R.setdefault('gills', []).append(g)
    ball('boca', 1, mat('boca', '#2a2040'), loc=(0, -0.37, -0.08), scale=(0.08, 0.02, 0.02), parent=head, seg=10)
    tail = empty('cola', (0, 0.45, 0.02), body); R['tail'] = tail
    ball('colab', 0.18, b, loc=(0, 0.08, 0.0), scale=(0.55, 1.1, 0.7), parent=tail)
    ball('aleta', 0.17, b2, loc=(0, 0.24, 0.06), scale=(0.14, 1.0, 1.0), parent=tail)
    R.update(root=root, body=body, tailsegs=[])
    return R

BUILD = {'ignito': ignito, 'burbujo': burbujo}
SCALE = 1.4   # las ánimas se ven algo más grandes que las personas, como en Ánima

def pose(R, k, act, f, n):
    body, head = R['body'], R['head']
    base_z = 0.46 if k == 'ignito' else 0.3
    body.location = Vector((0, 0, base_z)); body.rotation_euler = Euler((0, 0, 0)); body.scale = (1, 1, 1)
    head.rotation_euler = Euler((0, 0, 0)); R['eyes'].scale = (1, 1, 1)
    R['tail'].rotation_euler = Euler((0, 0, 0))
    for sd in ('FL', 'FR', 'BL', 'BR'):
        L = R['leg' + sd]; L.rotation_euler.x = 0
    for g in R.get('gills', []): g.scale = (1, 1, 1)
    p = 2 * math.pi * f / max(n, 1)
    if act in ('reposo', 'parpadeo'):
        body.scale = (1, 1, 1 + 0.035 * math.sin(p))
        head.location.z = 0.3 + 0.012 * math.sin(p) if k == 'ignito' else 0.2 + 0.012 * math.sin(p)
        R['tail'].rotation_euler.y = 0.18 * math.sin(p)
        for g in R.get('gills', []): g.scale = (1, 1, 1 + 0.12 * math.sin(p))
        if act == 'parpadeo': R['eyes'].scale = (1, 1, 0.15)
    elif act == 'correr':
        a = math.sin(p)
        R['legFL'].rotation_euler.x = R['legFR'].rotation_euler.x = 0.75 * a
        R['legBL'].rotation_euler.x = R['legBR'].rotation_euler.x = -0.75 * a
        body.location.z = base_z + 0.06 * abs(math.cos(p))
        body.rotation_euler.x = 0.12 * math.cos(p)
        R['tail'].rotation_euler.x = 0.3 + 0.15 * math.sin(p)
    elif act == 'atacar':   # se agacha, se lanza y vuelve
        t = [0.0, -0.25, 0.55, 0.75, 0.45, 0.1][f]
        body.location.y = -0.35 * max(t, 0) + 0.12 * min(t, 0) * -1
        body.rotation_euler.x = -0.22 * t
        body.location.z = base_z - 0.07 * (1 if t < 0 else 0) + 0.06 * max(t, 0)
        R['legFL'].rotation_euler.x = R['legFR'].rotation_euler.x = -0.8 * max(t, 0)
        R['legBL'].rotation_euler.x = R['legBR'].rotation_euler.x = 0.7 * max(t, 0)
        head.rotation_euler.x = -0.25 * max(t, 0)
    elif act == 'disparar':  # echa la cabeza atrás y lanza el ataque
        t = [0.0, 0.6, 1.0, -0.5][f]
        head.rotation_euler.x = 0.35 * t
        body.location.y = 0.05 * t
        body.rotation_euler.x = 0.1 * t
        if k == 'burbujo':
            for g in R['gills']: g.scale = (1, 1, 1 + 0.25 * max(t, 0))
    elif act == 'golpe':
        body.location.y = 0.15 if f == 0 else 0.08
        body.rotation_euler.x = 0.18
        body.scale = (1.08, 1, 0.9) if f == 0 else (1, 1, 1)
        R['eyes'].scale = (1, 1, 0.2)
    elif act == 'caer':      # se tambalea y queda tendido de lado
        t = f / (n - 1)
        body.rotation_euler.y = 1.45 * t
        body.location.z = base_z * (1 - 0.6 * t) + 0.04
        body.location.x = 0.18 * t
        R['eyes'].scale = (1, 1, 0.15 if f >= 2 else 1)
        R['tail'].rotation_euler.x = -0.6 * t
    elif act == 'animar':    # salto de alegría
        h = [0.0, 0.18, 0.28, 0.18][f]
        body.location.z = base_z + h
        R['legFL'].rotation_euler.x = R['legFR'].rotation_euler.x = -0.4 * (h > 0)
        R['legBL'].rotation_euler.x = R['legBR'].rotation_euler.x = 0.4 * (h > 0)
        head.rotation_euler.x = 0.2 * (h > 0)

ACTIONS = {'reposo': 4, 'parpadeo': 1, 'correr': 6, 'atacar': 6, 'disparar': 4, 'golpe': 2, 'caer': 5, 'animar': 4}

def run(k, views=VIEWS, actions=ACTIONS):
    kit.reset()
    R = BUILD[k]()
    R['root'].scale = (SCALE, SCALE, SCALE)
    for vn, rz in views.items():
        R['root'].rotation_euler = Euler((0, 0, rz))
        for act, n in actions.items():
            for f in range(n):
                pose(R, k, act, f, n)
                kit.render_sprite(os.path.join(OUT, k, '%s_%s_%d.png' % (act, vn, f)), 104, 104, (52, 90), elev=kit.CHAR_ELEV)

if __name__ == '__main__':
    q = os.environ.get('QUICK')
    for k in sys.argv[1:] or list(BUILD):
        if q: run(k, views={'frente': 0, 'lado': math.pi / 2, 'espalda': math.pi}, actions={'reposo': 1, 'atacar': 6, 'caer': 5})
        else: run(k)
        print('listo', k)
