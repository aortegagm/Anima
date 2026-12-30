# Suelo de Villa Musgo: arma el plano del pueblo (godot/datos/villa.json) y pinta el suelo
# (godot/arte/suelo/villa.png) en pixel art, con las sombras reales de casas y árboles
# calculadas en Blender.
import sys, os, math, json, random
sys.path.insert(0, os.path.dirname(__file__))
import numpy as np
import kit
from kit import mat, ball, box, cyl, empty, prism_roof
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), '..', 'godot')
TW, TH = 32, 20   # casilla en pantalla

# Mismo plano que js/maps.js de Ánima (villa_musgo), 30 × 24 casillas.
ROWS = [
    'TTTTTTTTTTTTTTTTTTTTTTTTTTTTTT',
    'TT..........................TT',
    'TT..fff....HHHHHHH....fff...TT',
    'TT.........HHHHHHH..........TT',
    'TT.........HHHHHHH..........TT',
    'TT.........HHHHHHH..........TT',
    'TT.........HHHDHHH..........TT',
    'TT............:..S..........TT',
    'TT...::::::::::::::::::::...TT',
    'TT..HHHHH.....:.....HHHHH...TT',
    'TT..HHHHH.....:.....HHHHH...TT',
    'TT..HHHHH.....:.....HHHHH...TT',
    'TT..HHDHH.....:.....HHDHH:::::',
    'TT....::::::::::::::::::::::TT',
    'TT............:.............TT',
    'TT.ff.........:........ff...TT',
    'TT.HHHH.......:......HHHHH..TT',
    'TT.HHHH.......:......HHHHH..TT',
    'TT.HHHH.......:......HHHHH..TT',
    'TT.HDHH.......:......HHHDH..TT',
    'TT............:..S..........TT',
    'TT............::............TT',
    'TTTTTTTTTTTTTT::TTTTTTTTTTTTTT',
    'TTTTTTTTTTTTTT::TTTTTTTTTTTTTT',
]
BUILDINGS = [
    dict(x=11, y=2, w=7, h=5, sprite='gimnasio', door=3, wall_h=2.4, roof_h=1.5),
    dict(x=4, y=9, w=5, h=4, sprite='centro', door=2, wall_h=1.9, roof_h=1.25),
    dict(x=20, y=9, w=5, h=4, sprite='tienda', door=2, wall_h=1.9, roof_h=1.25),
    dict(x=3, y=16, w=4, h=4, sprite='casa_a', door=1, wall_h=1.9, roof_h=1.25),
    dict(x=21, y=16, w=5, h=4, sprite='casa_b', door=3, wall_h=1.9, roof_h=1.25),
]

def layout():
    random.seed(11)
    W, H = len(ROWS[0]), len(ROWS)
    deco = []
    kinds = ['arbol1', 'arbol2', 'arbol3', 'arbol1', 'pino1', 'pino2']
    for y in range(H):
        for x in range(W):
            if ROWS[y][x] == 'T':
                deco.append(dict(k=random.choice(kinds), x=x + 0.5 + random.uniform(-0.25, 0.25), y=y + 0.85 + random.uniform(-0.15, 0.1), solid=True))
            if ROWS[y][x] == 'f':
                deco.append(dict(k='flores', x=x + 0.5, y=y + 0.7))
    deco += [
        dict(k='cartel', x=17.5, y=7.8, solid=True), dict(k='cartel', x=17.5, y=20.8, solid=True),
        dict(k='pozo', x=19.2, y=16.4, solid=True),
        dict(k='banco', x=11.9, y=15.3, solid=True),
        dict(k='farol', x=10.6, y=7.7, solid=True), dict(k='farol', x=18.5, y=7.7, solid=True),
        dict(k='farol', x=13.4, y=14.8, solid=True), dict(k='farol', x=15.6, y=14.8, solid=True),
        dict(k='arbusto', x=9.4, y=12.8, solid=True), dict(k='arbusto', x=19.6, y=12.8, solid=True),
        dict(k='arbusto', x=2.7, y=19.9, solid=True), dict(k='arbusto', x=26.5, y=19.9, solid=True),
        dict(k='flores', x=8.2, y=20.6), dict(k='flores', x=20.5, y=20.6), dict(k='flores', x=19.5, y=6.6),
        dict(k='flores', x=9.6, y=6.6), dict(k='arbol2', x=8.6, y=3.6, solid=True), dict(k='arbol3', x=21.0, y=3.8, solid=True),
        dict(k='arbol1', x=9.8, y=17.6, solid=True), dict(k='pino1', x=19.2, y=17.8, solid=True),
    ]
    for x in (2.5, 3.5, 5.5, 6.5):
        deco.append(dict(k='valla', x=x + 0.5 if x > 4 else x + 0.5, y=20.75, solid=True))
    return dict(rows=ROWS, w=W, h=H, tw=TW, th=TH, buildings=BUILDINGS, deco=deco)

# ------------------------------------------------------------------ sombras
def shadow_map(L):
    kit.reset()
    sc = kit.bpy.context.scene
    W, H = L['w'] * TW, L['h'] * TH
    plane = kit.bpy.data.objects.new
    import bmesh
    g = box('suelo', (L['w'] + 4, L['h'] + 4, 0.02), mat('suelo', '#ffffff'), loc=(L['w'] / 2, -L['h'] / 2, -0.01))
    hide = []
    def caster(o):
        o.visible_camera = False; hide.append(o); return o
    for b in L['buildings']:
        D = b['h'] - 0.55; fx = b['x'] + b['w'] / 2; fy = -(b['y'] + b['h']) + 0.25
        caster(box('muro', (b['w'] - 0.3, D, b['wall_h']), mat('x', '#ffffff'), loc=(fx, fy + D / 2, b['wall_h'] / 2)))
        caster(prism_roof('techo', b['w'] - 0.3, D, b['roof_h'], mat('x', '#ffffff'), loc=(fx, fy + D / 2, b['wall_h'])))
    for d in L['deco']:
        k = d['k']; x, y = d['x'], -d['y']
        if k.startswith('arbol'):
            caster(cyl('t', 0.13, 1.0, mat('x', '#ffffff'), loc=(x, y, 0.5)))
            caster(ball('c', 0.75, mat('x', '#ffffff'), loc=(x, y, 1.6), scale=(1, 0.85, 0.9)))
        elif k.startswith('pino'):
            caster(cyl('p', 0.6, 2.2, mat('x', '#ffffff'), loc=(x, y, 1.1), r2=0.05))
        elif k == 'farol':
            caster(cyl('f', 0.06, 1.9, mat('x', '#ffffff'), loc=(x, y, 0.95)))
        elif k == 'pozo':
            caster(cyl('w', 0.45, 1.4, mat('x', '#ffffff'), loc=(x, y + 0.45, 0.7)))
        elif k in ('cartel', 'banco', 'arbusto', 'valla'):
            caster(box('b', (0.8, 0.25, 0.7), mat('x', '#ffffff'), loc=(x, y, 0.35)))
    from mathutils import Vector
    sun = kit.bpy.data.objects['sun']
    sun.rotation_euler = Vector((-0.75, -0.55, 2.3)).normalized().to_track_quat('Z', 'Y').to_euler()
    kit.point_camera(W, H, (0, 0), (0, 0, 0))
    kit.set_pass('lit')
    kit.bpy.context.scene.cycles.samples = 48
    arr = kit._render_to_array(kit.TMP + '/sombra.png')
    lum = arr[..., :3].mean(-1)
    from scipy.ndimage import median_filter
    return median_filter(lum / max(np.percentile(lum, 95), 1e-3), size=3)

# ------------------------------------------------------------------ pintura
def hexa(h): return np.array(kit.hexc(h))

def value_noise(W, H, cell, seed):
    rng = np.random.default_rng(seed)
    gw, gh = W // cell + 2, H // cell + 2
    g = rng.random((gh, gw))
    ys, xs = np.mgrid[0:H, 0:W] / cell
    x0, y0 = xs.astype(int), ys.astype(int); fx, fy = xs - x0, ys - y0
    fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy)
    a = g[y0, x0]; b = g[y0, x0 + 1]; c = g[y0 + 1, x0]; d = g[y0 + 1, x0 + 1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy

BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0

def paint(L, light):
    W, H = L['w'] * TW, L['h'] * TH
    rng = np.random.default_rng(5)
    ys, xs = np.mgrid[0:H, 0:W]
    bay = BAYER[ys % 4, xs % 4]
    # máscara de camino a nivel de píxel, con bordes irregulares
    tile = np.array([[1.0 if c in ':D' else 0.0 for c in r] for r in L['rows']])
    forest = np.array([[1.0 if c == 'T' else 0.0 for c in r] for r in L['rows']])
    from scipy.ndimage import zoom, gaussian_filter
    def up(m):
        big = np.kron(m, np.ones((TH, TW)))
        return gaussian_filter(big, (TH * 0.28, TW * 0.28))
    pm = up(tile) + (value_noise(W, H, 6, 1) - 0.5) * 0.35
    path = pm > 0.48
    fm = up(forest) + (value_noise(W, H, 10, 2) - 0.5) * 0.3
    # pasto: tres tonos por manchas grandes + medianas, con trama ordenada en los bordes
    G = [hexa('#4f9a3c'), hexa('#62ad46'), hexa('#76bf50'), hexa('#8ccc5c')]
    n = value_noise(W, H, 40, 3) * 0.6 + value_noise(W, H, 12, 4) * 0.4
    n = n - fm * 0.35
    lvl = np.clip((n * 4.2 - 1.2 + (bay - 0.5) * 0.55).astype(int), 0, 3)
    img = np.zeros((H, W, 3))
    for i in range(4): img[lvl == i] = G[i]
    # matitas de pasto: pequeñas "v" oscuras con punta clara
    for _ in range(int(W * H / 140)):
        x, y = rng.integers(2, W - 3), rng.integers(3, H - 2)
        if path[y, x]: continue
        img[y, x - 1] = img[y, x + 1] = G[0] * 0.92
        img[y - 1, x - 1] = img[y - 1, x + 1] = G[0]
        img[y - 2, x + 1] = G[3]
    # puntitos claros
    for _ in range(int(W * H / 90)):
        x, y = rng.integers(0, W), rng.integers(0, H)
        if not path[y, x]: img[y, x] = G[3]
    # flores silvestres sueltas (pocas) y bajo las casillas 'f'
    fcol = [hexa('#f8f4f0'), hexa('#f4d040'), hexa('#f07a9a'), hexa('#b088e8')]
    for _ in range(int(W * H / 1800)):
        x, y = rng.integers(2, W - 2), rng.integers(2, H - 2)
        if path[y, x] or fm[y, x] > 0.4: continue
        c = fcol[rng.integers(0, 4)]
        img[y, x] = c; img[y - 1, x] = c; img[y, x - 1] = c; img[y, x + 1] = c; img[y + 1, x] = c
        img[y, x] = hexa('#f8d848')
    # camino de tierra con piedritas y borde
    P = [hexa('#b88a52'), hexa('#cfa466'), hexa('#ddb878'), hexa('#e8cc92')]
    pn = value_noise(W, H, 9, 7)
    plv = np.clip((pn * 3.2 - 0.6 + (bay - 0.5) * 0.6).astype(int), 1, 3)
    for i in range(4): img[path & (plv == i)] = P[i]
    from scipy.ndimage import binary_erosion, binary_dilation
    inner = binary_erosion(path, iterations=1)
    rim = path & ~inner
    img[rim] = P[0]
    grass_rim = binary_dilation(path, iterations=1) & ~path
    img[grass_rim] = G[0] * 0.85
    for _ in range(int(path.sum() / 60)):
        ys_, xs_ = np.nonzero(inner)
        k = rng.integers(0, len(ys_)); y, x = ys_[k], xs_[k]
        img[y, x] = P[3];
        if x + 1 < W: img[y, x + 1] = P[0]
    # luz y sombra (dos bandas; la sombra se enfría)
    sh = light < 0.72
    dark = img * np.array([0.72, 0.78, 0.9])
    img = np.where(sh[..., None], dark, img)
    # borde del bosque más oscuro (sotobosque)
    under = fm > 0.55
    img = np.where(under[..., None], img * np.array([0.78, 0.84, 0.9]), img)
    out = np.concatenate([img, np.ones((H, W, 1))], -1)
    return out

if __name__ == '__main__':
    L = layout()
    os.makedirs(os.path.join(ROOT, 'datos'), exist_ok=True)
    json.dump(L, open(os.path.join(ROOT, 'datos', 'villa.json'), 'w'), indent=1)
    light = shadow_map(L)
    img = paint(L, light)
    kit.save(img, os.path.join(ROOT, 'arte', 'suelo', 'villa.png'))
    print('listo suelo', img.shape)
