# Edificios, árboles y objetos de Villa Musgo. Salida: godot/arte/props/<nombre>.png
# y godot/arte/props.json con el punto de anclaje de cada dibujo.
# Origen de cada objeto: centro de su borde frontal (sur), a nivel del suelo.
import sys, os, math, json, random
sys.path.insert(0, os.path.dirname(__file__))
import kit
from kit import mat, ball, box, cyl, empty, prism_roof
from mathutils import Euler, Vector

OUT = os.path.join(os.path.dirname(__file__), '..', 'godot', 'arte', 'props')
META = {}

def window(x, y, z, w=0.5, h=0.55, parent=None, shutters=None):
    fr = mat('marco', '#f6efe0'); gl = mat('vidrio', '#7fb4d8'); gl2 = mat('vidrio2', '#c4e4f4')
    box('vmarco', (w + 0.1, 0.06, h + 0.1), fr, loc=(x, y - 0.02, z), parent=parent)
    box('vvidrio', (w, 0.06, h), gl, loc=(x, y - 0.05, z), parent=parent)
    box('vbrillo', (w * 0.3, 0.06, h * 0.45), gl2, loc=(x - w * 0.22, y - 0.06, z + h * 0.18), parent=parent)
    box('vcruz', (0.05, 0.06, h), fr, loc=(x, y - 0.07, z), parent=parent)
    box('vcruz2', (w, 0.06, 0.05), fr, loc=(x, y - 0.07, z), parent=parent)
    box('vrepisa', (w + 0.18, 0.14, 0.06), fr, loc=(x, y - 0.06, z - h / 2 - 0.06), parent=parent)
    if shutters:
        sm = mat('postigo' + shutters, shutters)
        for s in (-1, 1):
            box('post', (0.16, 0.05, h + 0.06), sm, loc=(x + s * (w / 2 + 0.14), y - 0.03, z), parent=parent)
    # macetero con flores
    pot = mat('maceta', '#a85a3a'); fl = mat('flor_ventana', '#f05a7a'); lv = mat('hoja', '#4a9a40')
    box('maceta', (w + 0.1, 0.16, 0.12), pot, loc=(x, y - 0.12, z - h / 2 - 0.14), parent=parent)
    for i in range(4):
        ball('fv', 0.06, lv if i % 2 else fl, loc=(x - w / 2 + 0.08 + i * (w - 0.16) / 3, y - 0.14, z - h / 2 - 0.04), parent=parent, seg=8)

def door(x, y, wide=0.74, high=1.38, col='#7a4a2a', double=False, parent=None):
    fr = mat('marcopuerta', '#5a3a24'); dm = mat('puerta' + col, col, tex='vplanks', scale=9); kn = mat('pomo', '#f0c040')
    box('pmarco', (wide + 0.14, 0.08, high + 0.08), fr, loc=(x, y - 0.02, high / 2), parent=parent)
    box('puerta', (wide, 0.08, high), dm, loc=(x, y - 0.05, high / 2), parent=parent)
    if double:
        box('pdiv', (0.04, 0.08, high), fr, loc=(x, y - 0.07, high / 2), parent=parent)
    for i in range(2):
        box('ptabla', (wide * (0.4 if double else 0.8), 0.06, 0.03), fr, loc=(x - (wide / 4 if double else 0), y - 0.08, 0.3 + i * 0.45), parent=parent)
    ball('pomo', 0.035, kn, loc=(x + wide * 0.32, y - 0.1, high * 0.5), parent=parent, seg=8)
    box('escalon', (wide + 0.4, 0.3, 0.08), mat('piedra', '#b8b0a0', tex='brick', scale=5), loc=(x, y - 0.18, 0.04), parent=parent)
    # farolito junto a la puerta
    lm = mat('hierro', '#3a3a4a'); ll = mat('luz', '#ffe08a', emit=True)
    box('farolito', (0.12, 0.1, 0.16), ll, loc=(x + wide / 2 + 0.22, y - 0.08, high * 0.92), parent=parent)
    box('farolitot', (0.16, 0.12, 0.04), lm, loc=(x + wide / 2 + 0.22, y - 0.08, high * 0.92 + 0.1), parent=parent)

def roof_tiles(w, d, h, col, base_z, front_y, over=0.15, parent=None):
    """Hileras de tejas sobre el faldón delantero (dan textura de pixel art)."""
    import colorsys
    r, g, b = kit.hexc(col); hh, ss, vv = colorsys.rgb_to_hsv(r, g, b)
    def shade(f, ds=0.0):
        c = colorsys.hsv_to_rgb(hh, min(1, ss + ds), min(1, vv * f)); return '#%02x%02x%02x' % tuple(int(x * 255) for x in c)
    rows = [mat('teja_a' + col, shade(1.0)), mat('teja_b' + col, shade(0.9, 0.04))]
    notch = mat('teja_n' + col, shade(0.62, 0.08))
    W = w / 2 + over; D = d / 2 + over
    a = math.atan2(h, D); L = math.hypot(D, h)
    n = 6
    nrm = Vector((0, -math.sin(a), math.cos(a)))
    for i in range(n):
        t = (i + 0.5) / n
        c = Vector((0, front_y - D * (1 - t), base_z + h * t)) + nrm * 0.045
        box('teja', (2 * W, L / n * 0.98, 0.05), rows[i % 2], loc=tuple(c), rot=(a, 0, 0), parent=parent)
        # juntas verticales escalonadas entre tejas
        t0 = i / n
        e = Vector((0, front_y - D * (1 - t0), base_z + h * t0)) + nrm * 0.075
        k = 0.28 if i % 2 else 0.0
        x = -W + 0.15 + k
        while x < W - 0.1:
            box('junta', (0.05, L / n * 0.7, 0.03), notch, loc=(x, e.y + math.cos(a) * L / n * 0.45, e.z + math.sin(a) * L / n * 0.45), rot=(a, 0, 0), parent=parent)
            x += 0.56

def house(name, w, d, wall='#efe2c4', roof='#6a9a44', timber='#6a4a30', door_x=0.0, roof_h=1.25,
          wall_h=2.3, chimney=True, porch=False, shutters=None, sign=None, sign_col=None, emblem=None,
          moss=0.0, double=False, wins=None, seed=1, dormer=False, walltex='planks', awning=None, extras=True):
    kit.reset(); random.seed(seed)
    root = empty('root')
    D = d - 0.55            # fondo real (deja un poco de pasto delante)
    cy = D / 2 + 0.25       # centro en Y (el frente queda en y = 0.25)
    wm = mat('muro', wall, tex=walltex, scale=6.5 if walltex == 'planks' else 3.0); rm = mat('techo', roof); tm = mat('viga', timber)
    st = mat('zocalo', '#a09a8a', tex='brick', scale=4.5, color2='#6e6a60')
    box('muros', (w - 0.3, D, wall_h), wm, loc=(0, cy, wall_h / 2), parent=root)
    box('zocalo', (w - 0.22, D + 0.08, 0.22), st, loc=(0, cy, 0.11), parent=root)
    fy = cy - D / 2
    # vigas a la vista (entramado)
    for x in (-(w - 0.3) / 2, (w - 0.3) / 2):
        box('vigav', (0.12, 0.12, wall_h), tm, loc=(x, fy - 0.01, wall_h / 2), parent=root)
    box('vigah', (w - 0.2, 0.1, 0.12), tm, loc=(0, fy - 0.01, wall_h - 0.06), parent=root)
    # techo
    prism_roof('techo', w - 0.3, D, roof_h, rm, loc=(0, cy, wall_h), parent=root, overhang=0.22)
    roof_tiles(w - 0.3, D, roof_h, roof, wall_h, cy, over=0.22, parent=root)
    box('cumbrera', (w + 0.2, 0.16, 0.12), mat('cumbre', timber), loc=(0, cy, wall_h + roof_h + 0.04), parent=root)
    if chimney:
        cx = (w - 0.3) / 2 - 0.6
        box('chimenea', (0.36, 0.36, 1.0), mat('ladrillo', '#b06048', tex='brick', scale=9, color2='#6a3a30'), loc=(cx, cy + 0.25, wall_h + roof_h * 0.6), parent=root)
        box('chimtope', (0.44, 0.44, 0.1), mat('ladrillo2', '#80463a'), loc=(cx, cy + 0.25, wall_h + roof_h * 0.6 + 0.52), parent=root)
    door(door_x, fy, double=double, wide=1.15 if double else 0.74, high=1.45 if double else 1.38, parent=root)
    # ventanas
    if wins is None:
        wins = []
        span = (w - 0.3) / 2 - 0.55
        for x in (-span, span):
            if abs(x - door_x) > 0.8: wins.append(x)
        if w >= 5:
            for x in (-span / 2.4, span / 2.4):
                if abs(x - door_x) > 0.8: wins.append(x)
    for x in wins:
        window(x, fy, wall_h * 0.52, w=0.6, h=0.68, parent=root, shutters=shutters)
    if awning:
        # toldo a rayas sobre la puerta y las ventanas
        am = mat('toldo', awning[0], tex='stripes', color2=awning[1], scale=5)
        for x in [door_x] + list(wins):
            ww = 1.3 if x == door_x else 0.8
            box('toldo', (ww, 0.5, 0.05), am, loc=(x, fy - 0.24, wall_h * (0.62 if x == door_x else 0.5) + 0.48), rot=(0.42, 0, 0), parent=root)
            box('toldob', (ww, 0.04, 0.1), am, loc=(x, fy - 0.47, wall_h * (0.62 if x == door_x else 0.5) + 0.36), parent=root)
    if extras:
        # barriles y cajas junto a la fachada
        bm_ = mat('barril', '#9a6a3e', tex='vplanks', scale=14); hm = mat('aro', '#4a4a52')
        cm = mat('caja', '#c8925a', tex='planks', scale=8)
        ex = (w - 0.3) / 2 - 0.2
        sx = 1 if door_x <= 0 else -1
        cyl('barril', 0.2, 0.5, bm_, loc=(sx * ex, fy - 0.3, 0.25), parent=root, seg=14)
        for zz in (0.1, 0.4): cyl('aro', 0.205, 0.04, hm, loc=(sx * ex, fy - 0.3, zz), parent=root, seg=14)
        box('caja', (0.36, 0.36, 0.34), cm, loc=(sx * (ex - 0.5), fy - 0.28, 0.17), parent=root)
    if porch:
        pm = mat('porche', timber)
        box('alero', (1.5, 0.7, 0.08), mat('techo', roof), loc=(door_x, fy - 0.35, 1.78), rot=(0.25, 0, 0), parent=root)
        for s in (-1, 1):
            box('poste', (0.08, 0.08, 1.74), pm, loc=(door_x + s * 0.65, fy - 0.62, 0.87), parent=root)
    if sign:
        sm = mat('cartel', sign_col or '#e85050')
        sz = wall_h - 0.36
        box('cartel', (1.8, 0.08, 0.42), sm, loc=(door_x, fy - 0.06, sz), parent=root)
        box('cartelb', (1.92, 0.06, 0.52), mat('cartelborde', '#f8f4e8'), loc=(door_x, fy - 0.03, sz), parent=root)
        if emblem:
            em = mat('emblema', emblem)
            box('emb1', (0.26, 0.1, 0.08), em, loc=(door_x - 0.6, fy - 0.12, sz), parent=root)
            box('emb2', (0.08, 0.1, 0.26), em, loc=(door_x - 0.6, fy - 0.12, sz), parent=root)
            for i in range(5):
                box('letra', (0.12, 0.1, 0.18), mat('letras', '#ffffff'), loc=(door_x - 0.25 + i * 0.2, fy - 0.12, sz), parent=root)
    if dormer:
        dx = -door_x * 0.6 if abs(door_x) > 0.3 else -(w - 0.3) / 4
        dz = wall_h + roof_h * 0.42; dy = cy - D / 2 * 0.55
        box('buhard', (0.8, 0.7, 0.7), wm, loc=(dx, dy, dz), parent=root)
        prism_roof('buhtecho', 0.8, 0.7, 0.35, rm, loc=(dx, dy, dz + 0.35), parent=root, overhang=0.08)
        window(dx, dy - 0.35, dz, w=0.36, h=0.36, parent=root)
    if moss:
        mm = mat('musgo', '#5a9a3a'); mm2 = mat('musgo2', '#7ab84a')
        a = math.atan2(roof_h, D / 2 + 0.22)
        for i in range(int(moss * 0.7)):
            t = random.uniform(0.15, 0.85); x = random.uniform(-(w - 0.4) / 2, (w - 0.4) / 2)
            y = cy - (D / 2 + 0.22) * (1 - t); z = wall_h + roof_h * t + 0.06
            ball('musgotecho', random.uniform(0.12, 0.22), mm if i % 2 else mm2, loc=(x, y, z), scale=(1.6, 1.0, 0.45),
                 rot=(a, 0, 0), parent=root, seg=10)
        for i in range(int(moss)):
            x = random.uniform(-(w - 0.3) / 2, (w - 0.3) / 2)
            side = random.random()
            if side < 0.5:   # sobre el alero del techo
                ball('musgo', random.uniform(0.12, 0.2), mm if i % 2 else mm2,
                     loc=(x, fy - 0.2, wall_h + 0.08), scale=(1.4, 1, 0.7), parent=root, seg=10)
            else:            # enredadera en la base del muro
                if abs(x - door_x) < 0.7: continue
                ball('mata', random.uniform(0.16, 0.26), mm if i % 2 else mm2,
                     loc=(x, fy - 0.06, 0.18), scale=(1.3, 0.8, 1), parent=root, seg=10)
    Wpx = int(w * 32 + 48); Hpx = int(d * 20 + (wall_h + roof_h + 1.2) * 25 + 20)
    anchor = (Wpx // 2, Hpx - 10)
    kit.render_sprite(os.path.join(OUT, name + '.png'), Wpx, Hpx, anchor)
    META[name] = dict(anchor=anchor, size=[Wpx, Hpx])

def gym():
    """Gimnasio de Hiedra: tipo Planta, fachada con columnas, puertas dobles, musgo y hojas."""
    kit.reset(); random.seed(7)
    root = empty('root')
    w, d = 7, 5; D = d - 0.55; cy = D / 2 + 0.25; fy = cy - D / 2
    wm = mat('muro', '#e8dcc0', tex='brick', scale=2.2, color2='#b8ac90'); rm = mat('techo', '#4f8a3c'); tm = mat('viga', '#5a4030')
    st = mat('zocalo', '#8e9a7a', tex='brick', scale=4.5, color2='#5e6a4e'); col = mat('columna', '#f4ecd8')
    wh = 2.8; rh = 1.5
    box('muros', (w - 0.3, D, wh), wm, loc=(0, cy, wh / 2), parent=root)
    box('zocalo', (w - 0.2, D + 0.1, 0.3), st, loc=(0, cy, 0.15), parent=root)
    prism_roof('techo', w - 0.3, D, rh, rm, loc=(0, cy, wh), parent=root, overhang=0.3)
    roof_tiles(w - 0.3, D, rh, '#4f8a3c', wh, cy, over=0.3, parent=root)
    box('cumbrera', (w + 0.4, 0.2, 0.14), mat('cumbre', '#3a6a2e'), loc=(0, cy, wh + rh + 0.05), parent=root)
    # frontón con hoja gigante
    box('fronton', (2.6, 0.2, 0.9), mat('fronton', '#f4ecd8'), loc=(0, fy - 0.35, wh + 0.42), parent=root)
    leaf = mat('hojagym', '#3fae4a'); leaf2 = mat('hojagym2', '#2a7a34')
    ball('hoja', 0.34, leaf, loc=(0, fy - 0.48, wh + 0.45), scale=(1.5, 0.3, 0.9), parent=root)
    box('nervio', (0.85, 0.05, 0.05), leaf2, loc=(0, fy - 0.58, wh + 0.45), parent=root)
    # pórtico con columnas
    box('portico', (3.2, 1.0, 0.16), mat('techo', '#4f8a3c'), loc=(0, fy - 0.45, wh - 0.05), parent=root)
    for x in (-1.4, -0.5, 0.5, 1.4):
        cyl('col', 0.13, wh - 0.12, col, loc=(x, fy - 0.85, (wh - 0.12) / 2), parent=root, seg=12)
        box('capitel', (0.36, 0.36, 0.1), col, loc=(x, fy - 0.85, wh - 0.14), parent=root)
    box('escalinata', (3.4, 1.2, 0.12), mat('piedra', '#c8c0ae'), loc=(0, fy - 0.6, 0.06), parent=root)
    door(0, fy, wide=1.2, high=1.75, col='#4a7a3a', double=True, parent=root)
    for x in (-2.45, 2.45):
        window(x, fy, wh * 0.55, w=0.6, h=0.7, parent=root)
    mm = mat('musgo', '#5a9a3a'); mm2 = mat('musgo2', '#7ab84a'); fl = mat('florgym', '#f4d040')
    for i in range(26):
        x = random.uniform(-3.3, 3.3); z = random.choice([wh + 0.05, 0.2, 0.2, random.uniform(0.4, 1.6)])
        if abs(x) < 1.7 and z < wh: continue
        ball('m', random.uniform(0.13, 0.24), mm if i % 2 else mm2, loc=(x, fy - 0.1, z), scale=(1.3, 0.8, 0.9), parent=root, seg=10)
        if i % 5 == 0: ball('f', 0.05, fl, loc=(x + 0.05, fy - 0.25, z + 0.08), parent=root, seg=8)
    # macetas a los lados de la escalinata
    for x in (-1.9, 1.9):
        cyl('maceta', 0.22, 0.35, mat('maceta', '#a85a3a'), loc=(x, fy - 1.0, 0.18), parent=root, r2=0.17, seg=12)
        ball('arbusto', 0.32, mm2, loc=(x, fy - 1.0, 0.55), parent=root)
    Wpx = int(w * 32 + 60); Hpx = int(d * 20 + (wh + rh + 1.4) * 25 + 34)
    anchor = (Wpx // 2, Hpx - 14)
    kit.render_sprite(os.path.join(OUT, 'gimnasio.png'), Wpx, Hpx, anchor)
    META['gimnasio'] = dict(anchor=anchor, size=[Wpx, Hpx])

def tree(name, kind='round', seed=0, scale=1.0, tint=0):
    kit.reset(); random.seed(seed)
    root = empty('root')
    tr = mat('tronco', '#6a4428');
    greens = [('#3f8a3a', '#5aa846', '#2e6a32'), ('#4a9440', '#6cb850', '#346e30'), ('#3a7e46', '#56a05a', '#285e36')][tint]
    g1, g2, g3 = (mat('copa%d' % i, c) for i, c in enumerate(greens))
    if kind == 'round':
        tr = mat('tronco', '#6a4428', tex='vplanks', scale=18, color2='#4a2e1c')
        cyl('tronco', 0.13 * scale, 1.1 * scale, tr, loc=(0, 0.0, 0.55 * scale), parent=root, r2=0.09 * scale)
        g1 = mat('copa0', greens[0], tex='noise', color2=greens[2], scale=7)
        g2 = mat('copa1', greens[1], tex='noise', color2=greens[0], scale=7)
        # muchos racimos pequeños sobre una esfera achatada: siluetas con «bultos» como el pixel art
        n = 26
        for i in range(n):
            th = math.acos(1 - 2 * (i + 0.5) / n); ph = i * 2.39996
            x = math.sin(th) * math.cos(ph) * 0.62; y = math.sin(th) * math.sin(ph) * 0.5; z = math.cos(th) * 0.5
            if z < -0.35: continue
            ball('racimo', random.uniform(0.2, 0.28) * scale, g2 if z > 0.15 or y < -0.2 else g1,
                 loc=(x * scale, y * scale, (1.6 + z) * scale), parent=root, seg=12)
        ball('copa', 0.62 * scale, g1, loc=(0, 0, 1.58 * scale), scale=(1.1, 0.9, 0.85), parent=root, seg=16)
        if seed % 3 == 0:  # frutos
            fr = mat('fruto', '#e84a3a')
            for i in range(5):
                a = random.uniform(-2.6, -0.5)
                ball('fruto', 0.06, fr, loc=(math.cos(a) * 0.62 * scale, math.sin(a) * 0.55 * scale, (1.35 + random.uniform(0, 0.55)) * scale), parent=root, seg=8)
        Wpx, Hpx = int(64 * scale + 20), int(104 * scale + 16)
    else:  # pino
        cyl('tronco', 0.11 * scale, 0.6 * scale, tr, loc=(0, 0, 0.3 * scale), parent=root)
        for i, (r, z) in enumerate(((0.62, 0.7), (0.5, 1.2), (0.36, 1.7), (0.2, 2.1))):
            cyl('capa', r * scale, 0.75 * scale, [g3, g1, g2, g1][i], loc=(0, 0, z * scale), r2=0.02, parent=root, seg=10, smooth=False)
        Wpx, Hpx = int(48 * scale + 16), int(104 * scale + 12)
    anchor = (Wpx // 2, Hpx - 8)
    kit.render_sprite(os.path.join(OUT, name + '.png'), Wpx, Hpx, anchor)
    META[name] = dict(anchor=anchor, size=[Wpx, Hpx])

def small(name, builder, Wpx, Hpx, ay=6):
    kit.reset(); root = empty('root'); builder(root)
    anchor = (Wpx // 2, Hpx - ay)
    kit.render_sprite(os.path.join(OUT, name + '.png'), Wpx, Hpx, anchor)
    META[name] = dict(anchor=anchor, size=[Wpx, Hpx])

def b_sign(r):
    wd = mat('madera', '#9a6a3e'); wd2 = mat('madera2', '#c8925a')
    box('poste', (0.1, 0.1, 0.8), wd, loc=(0, 0, 0.4), parent=r)
    box('tabla', (0.8, 0.08, 0.45), wd2, loc=(0, -0.06, 0.75), parent=r, bevel=0.02)
    for i in range(3):
        box('letra', (0.5 - i * 0.1, 0.05, 0.04), wd, loc=(-0.05 * i, -0.11, 0.86 - i * 0.1), parent=r)

def b_lamp(r):
    m = mat('hierro', '#3a3a4a'); l = mat('luz', '#ffe08a', emit=True)
    cyl('poste', 0.05, 1.6, m, loc=(0, 0, 0.8), parent=r)
    box('farol', (0.24, 0.24, 0.3), l, loc=(0, 0, 1.72), parent=r)
    cyl('tapa', 0.2, 0.12, m, loc=(0, 0, 1.92), r2=0.02, parent=r, seg=8)

def b_fence(r):
    wd = mat('valla', '#d8c8a8')
    for x in (-0.45, 0.0, 0.45):
        box('estaca', (0.09, 0.09, 0.55), wd, loc=(x, 0, 0.27), parent=r)
    for z in (0.18, 0.4):
        box('travesano', (1.0, 0.06, 0.07), wd, loc=(0, -0.03, z), parent=r)

def b_bush(r):
    g1 = mat('arb1', '#4a9a40'); g2 = mat('arb2', '#6cbc4e')
    for i, (x, z, rr) in enumerate(((-0.2, 0.25, 0.28), (0.2, 0.25, 0.28), (0, 0.42, 0.3))):
        ball('a', rr, g1 if i % 2 else g2, loc=(x, 0, z), parent=r, seg=12)

def b_flowers(r):
    random.seed(3)
    cols = [mat('fl%d' % i, c) for i, c in enumerate(('#f05a7a', '#f4d040', '#f8f4f0', '#b070e0'))]
    st = mat('tallo', '#3a8a34')
    for i in range(7):
        x, y = random.uniform(-0.4, 0.4), random.uniform(-0.3, 0.3)
        cyl('t', 0.015, 0.2, st, loc=(x, y, 0.1), parent=r, seg=6)
        ball('f', 0.07, cols[i % 4], loc=(x, y, 0.22), parent=r, seg=8)

def b_well(r):
    s = mat('piedrapozo', '#a8a498'); wd = mat('madera', '#9a6a3e'); rf = mat('techopozo', '#a87844'); w = mat('agua', '#4a8ac8')
    cyl('brocal', 0.45, 0.5, s, loc=(0, 0.45, 0.25), parent=r, seg=16, smooth=False)
    cyl('agua', 0.36, 0.02, w, loc=(0, 0.45, 0.48), parent=r, seg=16)
    for x in (-0.4, 0.4):
        box('pilar', (0.08, 0.08, 1.1), wd, loc=(x, 0.45, 0.55), parent=r)
    prism_roof('tejado', 1.0, 0.8, 0.4, rf, loc=(0, 0.45, 1.08), parent=r, overhang=0.05)

def b_bench(r):
    wd = mat('banco', '#b07a48'); m = mat('hierro', '#3a3a4a')
    box('asiento', (1.1, 0.35, 0.07), wd, loc=(0, 0, 0.38), parent=r)
    box('respaldo', (1.1, 0.06, 0.3), wd, loc=(0, 0.16, 0.62), parent=r)
    for x in (-0.45, 0.45):
        box('pata', (0.06, 0.3, 0.38), m, loc=(x, 0, 0.19), parent=r)

if __name__ == '__main__':
    only = sys.argv[1:]
    jobs = {
        'gimnasio': gym,
        'centro': lambda: house('centro', 5, 4, wall='#f8f4ec', roof='#d8504a', timber='#a83a3a', door_x=0.0, walltex=None, extras=False, awning=('#f8f4ec', '#e85a5a'),
                                sign='CENTRO', sign_col='#e85a5a', emblem='#ffffff', chimney=False, porch=False, double=True, seed=2),
        'tienda': lambda: house('tienda', 5, 4, wall='#eef2f8', roof='#4a78c8', timber='#2e4e8a', door_x=0.0, walltex=None, awning=('#f8f8f8', '#4a78c8'),
                                sign='TIENDA', sign_col='#4a78c8', emblem='#f4d040', chimney=False, double=True, seed=3),
        'casa_a': lambda: house('casa_a', 4, 4, wall='#efe2c4', roof='#a87844', door_x=-0.6, shutters='#4a8a50', moss=8, porch=True, seed=4, dormer=True),
        'casa_b': lambda: house('casa_b', 5, 4, wall='#dfe6c8', roof='#5a8a50', door_x=0.9, shutters='#a8603a', moss=12, seed=5, dormer=True),
        'arbol1': lambda: tree('arbol1', 'round', 1, 1.0, 0),
        'arbol2': lambda: tree('arbol2', 'round', 2, 1.1, 1),
        'arbol3': lambda: tree('arbol3', 'round', 3, 0.95, 2),
        'pino1': lambda: tree('pino1', 'pine', 4, 1.0, 2),
        'pino2': lambda: tree('pino2', 'pine', 5, 1.15, 0),
        'cartel': lambda: small('cartel', b_sign, 40, 48),
        'farol': lambda: small('farol', b_lamp, 24, 64),
        'valla': lambda: small('valla', b_fence, 44, 36),
        'arbusto': lambda: small('arbusto', b_bush, 40, 36),
        'flores': lambda: small('flores', b_flowers, 40, 32, ay=10),
        'pozo': lambda: small('pozo', b_well, 48, 72, ay=6),
        'banco': lambda: small('banco', b_bench, 48, 40),
    }
    mp = os.path.join(os.path.dirname(OUT), 'props.json')
    if os.path.exists(mp): META.update(json.load(open(mp)))
    for k, fn in jobs.items():
        if only and k not in only: continue
        fn(); print('listo', k)
    json.dump(META, open(mp, 'w'), indent=1)
