# Todos los mapas del juego de JavaScript para Godot.
# Lee godot/datos/js/maps.json (sacado del juego armado con tools/exportar_js.js) y deja, por mapa:
#   godot/datos/mapas/<id>.json  -> plano, gente, entrenadores, carteles, objetos, salidas, pasto, decorado y bloques 3D
#   godot/arte/tex3d/suelo_<id>.png -> el suelo pintado (pasto, caminos, arena, agua, ceniza, cueva, pisos)
# Villa Musgo conserva su suelo y decorado hechos en Blender (datos/villa.json); solo se le suma lo del juego.
# Uso: python3 juego-godot/blender/convertir.py [id ...]
import os, sys, json, random
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, binary_erosion, binary_dilation
sys.path.insert(0, os.path.dirname(__file__))
from mapas import pintar_campo, rects, guardar_png, value_noise, BAYER, mask, up, hexa, TW, TH, ROOT

JS = os.path.join(ROOT, 'datos', 'js')
def js(n): return json.load(open(os.path.join(JS, n + '.json')))
MAPS = js('maps'); TILEDEF = js('tiledef'); CLASS_PAY = js('class_pay')
GENTE = set(os.listdir(os.path.join(ROOT, 'arte', 'gente')))
OUT = os.path.join(ROOT, 'datos', 'mapas')
os.makedirs(OUT, exist_ok=True)

SOLID = {c for c, d in TILEDEF.items() if d.get('solid')}
# se puede pisar: todo lo que no es sólido (el bordillo '=' se salta solo hacia abajo: lo maneja jugar.gd)
LIBRES = ''.join(sorted(c for c in TILEDEF if c not in SOLID and c != '0'))
VISTA = {'down': 'frente', 'up': 'espalda', 'left': 'izq', 'right': 'lado'}
ESTILO = {'center': 'centro', 'mart': 'tienda', 'house': 'casa_a', 'house2': 'casa_b', 'house3': 'casa_a', 'chalet': 'casa_b',
          'gym': 'gimnasio', 'lab': 'lab', 'dock': 'casa_b', 'forge': 'forja', 'tower': 'torre'}
NOMBRE_LOOK = {'mom': 'Mamá', 'sister': 'Hermana', 'prof': 'Prof. Ceiba', 'nurse': 'Enfermera', 'clerk': 'Dependiente', 'rival': 'Rival',
               'guide': 'Guía', 'oldman': 'Anciano', 'oldwoman': 'Anciana', 'worker': 'Obrero', 'scientist': 'Ayudante', 'sailor': 'Marinero',
               'fisher': 'Pescador', 'farmer': 'Granjero', 'baker': 'Panadera', 'guard': 'Guardia', 'mailman': 'Cartero', 'smith': 'Herrero',
               'monk': 'Monje', 'grunt': 'Recluta Eclipse', 'vesper': 'Vesper', 'nyx': 'Nyx', 'hiedra': 'Hiedra', 'bruna': 'Bruna', 'neron': 'Nerón',
               'ascua': 'Ascua', 'brisa': 'Brisa', 'selene': 'Selene'}
MUSICA = {'battle': 'combate'}
QUITA = {'U': 'cortar', 'V': 'romper', '¥': 'romper'}   # obstáculos que se quitan con una habilidad de campo

def tipo(m):
    return 'exterior' if m.get('outdoor') else ('cueva' if m.get('cave') or any('C' in r for r in m['rows'][:2]) else 'interior')

# ------------------------------------------------------------------ suelo
def tabla(rows, tbl, default):
    """matriz de índices de material por casilla"""
    return np.array([[tbl.get(c, default) for c in r] for r in rows])

def mancha(rows, chars, blur=0.28, n=0.3, seed=1):
    H, W = len(rows) * TH, len(rows[0]) * TW
    return up(mask(rows, chars), blur) + (value_noise(W, H, 7, seed) - 0.5) * n

def tono(img, m, pal, seed, cell=9, esc=3.2):
    """pinta la zona m con una paleta de 4 tonos y trama ordenada (pixel art)"""
    H, W = m.shape
    ys, xs = np.mgrid[0:H, 0:W]
    bay = BAYER[ys % 4, xs % 4]
    n = value_noise(W, H, cell, seed)
    lv = np.clip((n * esc - 0.6 + (bay - 0.5) * 0.6).astype(int), 0, 3)
    for i in range(4):
        img[m & (lv == i)] = pal[i]
    inner = binary_erosion(m, iterations=1)
    img[m & ~inner] = pal[0]

P_ARENA = [hexa(h) for h in ('#d0b070', '#e0c484', '#ecd49a', '#f4e2b4')]
P_AGUA = [hexa(h) for h in ('#2a66b0', '#3a7ed0', '#4e96e0', '#7ab8f0')]
P_CENIZA = [hexa(h) for h in ('#4a4244', '#5a5052', '#6a6062', '#7c7274')]
P_QUEMADO = [hexa(h) for h in ('#3a2e22', '#4a3a2a', '#5a4832', '#6a5638')]
P_LAVA = [hexa(h) for h in ('#c83a10', '#f0681c', '#ff9a30', '#ffd060')]
P_MADERA = [hexa(h) for h in ('#6a4628', '#86603a', '#9c7448', '#b68c5a')]
P_CUEVA = [hexa(h) for h in ('#4a4238', '#544a40', '#5e5448', '#6a6052')]
P_CAGUA = [hexa(h) for h in ('#1a3a60', '#224a78', '#2e5c8c', '#4a7aa8')]

def tablones(img, m, pal, horiz=True, seed=3):
    """madera en tablas (puentes, muelles, pisos)"""
    H, W = m.shape
    ys, xs = np.mgrid[0:H, 0:W]
    a, b = (ys, xs) if horiz else (xs, ys)
    fila = a // 6
    rng = np.random.default_rng(seed)
    off = rng.integers(0, 40, size=fila.max() + 2)
    col = (b + off[fila]) % 40
    base = np.full((H, W), 2)
    base[(fila % 3) == 1] = 1
    base[(fila % 4) == 3] = 3
    base[a % 6 == 0] = 0
    base[col == 0] = 0
    vn = value_noise(W, H, 5, seed) > 0.78
    base[vn & (base > 0)] -= 1
    for i in range(4):
        img[m & (base == i)] = pal[i]

def sombra_bordes(img, solido, fuerza=0.35):
    """oscurece el suelo al pie de muros y rocas (ambient occlusion pintado)"""
    s = gaussian_filter(up(solido, 0.0), (TH * 0.5, TW * 0.5))
    img *= (1 - np.clip(s, 0, 1) * fuerza)[..., None]

def pintar_exterior(m, deco):
    rows = m['rows']
    volc = m.get('volcanic') or any('%' in r for r in rows)
    base = [r.translate(str.maketrans({c: '.' for c in 's~%&APKW¦¬®Mwc'})) for r in rows]
    img = pintar_campo(base, deco, seed=hash(m['id']) % 1000)
    H, W = img.shape[:2]
    if volc:   # en la zona volcánica el pasto es más seco
        img = img * np.array([1.08, 0.92, 0.72])
    for chars, pal, seed in (('%¦¬®', P_CENIZA, 11), ('&', P_QUEMADO, 12), ('s', P_ARENA, 13)):
        if any(c in r for r in rows for c in chars):
            tono(img, mancha(rows, chars + ('K' if chars == 's' else ''), 0.25, 0.3, seed) > 0.5, pal, seed)
    if any('~' in r for r in rows):
        ag = mancha(rows, '~', 0.18, 0.15, 14) > 0.5
        orilla = binary_dilation(ag, iterations=3) & ~ag
        img[orilla] = img[orilla] * 0.75 + P_ARENA[1] * 0.25
        tono(img, ag, P_AGUA, 14, cell=14, esc=3.0)
        ys, xs = np.mgrid[0:H, 0:W]
        ola = ag & (((xs + (ys // 3) * 7) % 23) < 4) & (ys % 6 == 0)
        img[ola] = P_AGUA[3]
    if any('A' in r for r in rows):
        lv = mancha(rows, 'A', 0.2, 0.2, 15) > 0.5
        tono(img, lv, P_LAVA, 15, cell=8)
        brillo = binary_dilation(lv, iterations=4) & ~lv
        img[brillo] = img[brillo] * 0.7 + P_LAVA[2] * 0.3
    for ch, horiz in (('P', False), ('K', True)):
        if any(ch in r for r in rows):
            tablones(img, up(mask(rows, ch), 0.0) > 0.5, P_MADERA, horiz, 16)
    sombra_bordes(img, mask(rows, 'WHM'), 0.25)
    return img

def pintar_cueva(m):
    rows = m['rows']
    H, W = len(rows) * TH, len(rows[0]) * TW
    img = np.zeros((H, W, 3))
    todo = np.ones((H, W), bool)
    tono(img, todo, P_CUEVA, 21, cell=12, esc=3.4)
    rng = np.random.default_rng(22)
    for _ in range(int(W * H / 160)):   # piedritas
        x, y = rng.integers(1, W - 2), rng.integers(1, H - 2)
        img[y, x] = P_CUEVA[3]; img[y + 1, x] = P_CUEVA[0]
    if any('w' in r for r in rows):
        tono(img, mancha(rows, 'w', 0.18, 0.15, 23) > 0.5, P_CAGUA, 23, cell=14)
    if any('L' in r for r in rows):
        tablones(img, up(mask(rows, 'L'), 0.0) > 0.5, P_MADERA, True, 24)
    sombra_bordes(img, mask(rows, 'C'), 0.55)
    return img

PISO = {'_': 'madera', 't': 'baldosa', 'g': 'gym', 'c': 'cueva', 'm': 'tapete', 'r': 'alfombra', 'u': 'madera', 'k': 'baldosa'}
def pintar_interior(m):
    rows = m['rows']
    H, W = len(rows) * TH, len(rows[0]) * TW
    img = np.zeros((H, W, 3))
    # el piso de debajo de los muebles es el más común de la sala
    cuenta = {}
    for r in rows:
        for c in r:
            if c in PISO: cuenta[PISO[c]] = cuenta.get(PISO[c], 0) + 1
    fondo = max(cuenta, key=cuenta.get) if cuenta else 'madera'
    kinds = np.array([[PISO.get(c, fondo) for c in r] for r in rows])
    big = np.repeat(np.repeat(kinds, TH, 0), TW, 1)
    ys, xs = np.mgrid[0:H, 0:W]
    bay = BAYER[ys % 4, xs % 4]
    z = big == 'madera'
    if z.any(): tablones(img, z, P_MADERA, True, 31)
    z = big == 'baldosa'
    if z.any():
        ch = ((xs // 16) + (ys // 10)) % 2
        img[z] = np.where(ch[z, None] == 0, hexa('#e8e0d0'), hexa('#d8cebc'))
        img[z & ((xs % 16 == 0) | (ys % 10 == 0))] = hexa('#b8ae9c')
    z = big == 'gym'
    if z.any():
        tono(img, z, [hexa(h) for h in ('#5a8a4a', '#6a9c56', '#7aae62', '#8cbe70')], 32, cell=10)
    z = big == 'cueva'
    if z.any(): tono(img, z, [hexa(h) for h in ('#6a5a48', '#7a6a54', '#8a7a62', '#9a8a70')], 33, cell=10)
    z = big == 'tapete'
    if z.any():
        img[z] = hexa('#b83a3a'); img[z & ((xs % 32 < 2) | (xs % 32 > 29) | (ys % 20 < 2) | (ys % 20 > 17))] = hexa('#e8c060')
    z = big == 'alfombra'
    if z.any():
        img[z] = np.where((bay[z] > 0.5)[:, None], hexa('#4a6ab0'), hexa('#5a7ac0'))
    sombra_bordes(img, mask(rows, 'xXZnbapevqhkjY'), 0.3)
    return img

# ------------------------------------------------------------------ decorado y bloques
def decorado(m, t):
    rows = m['rows']
    random.seed(hash(m['id']) % 10000)
    forest = m.get('bg') == 'forest'
    kinds = ['pino1', 'pino2', 'arbol1', 'pino1', 'arbol2', 'pino2'] if forest else ['arbol1', 'arbol2', 'arbol3', 'arbol1', 'pino1', 'pino2']
    deco, bloques = [], []
    H, W = len(rows), len(rows[0])
    def d(k, x, y, **kw):
        e = dict(k=k, x=round(x, 3), y=round(y, 3)); e.update(kw); deco.append(e)
    for y, r in enumerate(rows):
        for x, c in enumerate(r):
            cx, cy = x + 0.5, y + 0.8
            if c == 'T':
                d(random.choice(kinds), cx + random.uniform(-0.25, 0.25), y + 0.85 + random.uniform(-0.15, 0.1), solid=True)
            elif c == 'f': d('flores', cx, y + 0.7)
            elif c == 'F': d('valla', cx, y + 0.75, solid=True)
            elif c in 'S¦Y' and t != 'interior': d('cartel', cx, cy, solid=True)
            elif c in 'l¬': d('farol', cx, cy, solid=True)
            elif c == 'y': d('banco', cx, cy, solid=True)
            elif c == 'B': d('arbusto', cx, cy, solid=True, s=1.05)
            elif c == 'U': d('arbusto', cx, cy, solid=True, s=0.95, quitar='cortar', tile=[x, y])
            elif c == 'E': d('arbusto', cx, cy, solid=True, s=0.8); d('flores', cx, y + 0.95)
            elif c == 'O': d('barril', cx, cy, solid=True)
            elif c == 'Q': d('buzon', cx, cy, solid=True)
            elif c in 'R®': d('roca', cx, cy, solid=True, tint='#8a7e72' if c == 'R' else '#5a5052')
            elif c == 'V': d('roca', cx, cy, solid=True, tint='#a08a6a', grieta=True, quitar='romper', tile=[x, y])
            elif c == '¥': d('roca', cx, cy, solid=True, tint='#5a4e54', grieta=True, quitar='romper', tile=[x, y], s=1.3)
            elif c == 'o': d('roca', cx, cy, solid=True, tint='#6a5e62' if t == 'cueva' else '#8a7a62')
            elif c == 'Ψ': d('grieta', cx, y + 0.6, solid=True)
            elif c == 'q': d('maceta', cx, cy, solid=True)
            elif c == 'j': d('estatua', cx, cy, solid=True)
    # bloques: muros de cueva y acantilados por tramos de la misma fila (menos piezas que dibujar)
    def tramos(ch, h, tex, tint, y0=0.0, dz0=0.0, dz1=1.0):
        for y, r in enumerate(rows):
            x = 0
            while x < W:
                if r[x] in ch:
                    x1 = x
                    while x1 < W and r[x1] in ch: x1 += 1
                    bloques.append([x, y + dz0, x1, y + dz1, y0, h, tex, tint])
                    x = x1
                else: x += 1
    if t == 'cueva':
        # muro alto solo donde arriba también hay muro; el que tiene suelo al norte (queda entre la
        # cámara y el jugador) va bajo, para no taparlo
        for y, r in enumerate(rows):
            x = 0
            while x < W:
                if r[x] == 'C':
                    bajo = y > 0 and rows[y - 1][x] != 'C'
                    x1 = x
                    while x1 < W and r[x1] == 'C' and (y > 0 and rows[y - 1][x1] != 'C') == bajo: x1 += 1
                    bloques.append([x, y, x1, y + 1, 0.0, 0.45 if bajo else 1.7, 'piedra', '#7a6e62'])
                    x = x1
                else: x += 1
    tramos('W', 1.25, 'piedra', '#9a8266')
    tramos('M', 1.25, 'piedra', '#1a1418')      # boca de la cueva (oscura)
    tramos('=', 0.22, 'piedra', '#7c8a5c', 0.0, 0.55, 1.0)   # bordillo: un escalón bajo
    if t == 'interior':
        MUEBLE = {'n': (0.95, 'madera_clara', '#ffffff', 0.15, 0.9), 'b': (1.9, 'madera', '#ffffff', 0.05, 0.75),
                  'a': (0.75, 'madera_clara', '#ffffff', 0.15, 0.9), 'p': (1.05, 'yeso', '#8890a0', 0.2, 0.8),
                  'e': (0.5, 'yeso', '#f0f0f8', 0.0, 1.0), 'v': (0.9, 'yeso', '#3a3a48', 0.25, 0.75),
                  'k': (1.35, 'yeso', '#6a7a94', 0.1, 0.85), 'h': (1.1, 'yeso', '#f4a8c0', 0.1, 0.9),
                  'Y': (1.6, 'madera', '#ffffff', 0.6, 0.8)}
        for y, r in enumerate(rows):
            for x, c in enumerate(r):
                if c in MUEBLE:
                    h, tex, tint, z0, z1 = MUEBLE[c]
                    bloques.append([x + 0.06, y + z0, x + 0.94, y + z1, 0.0, h, tex, tint])
                elif c in 'xXZ' and 0 < y < H - 1 and 0 < x < W - 1:   # muros interiores (no los del borde)
                    bloques.append([x, y, x + 1, y + 1, 0.0, 2.2, 'tablas_gym' if c == 'Z' else 'yeso', '#d8ccb8'])
    return deco, bloques

# ------------------------------------------------------------------ lo que pasa en el mapa
def pos(x, y): return [x + 0.5, y + 0.7]

def vagar(m, x, y):
    """una vuelta corta alrededor de su casilla por donde se pueda caminar"""
    rows = m['rows']; pts = [pos(x, y)]
    for dx, dy in ((1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0)):
        xx, yy = x + dx, y + dy
        if 0 <= yy < len(rows) and 0 <= xx < len(rows[0]) and rows[yy][xx] not in SOLID:
            pts.append(pos(xx, yy))
    return pts if len(pts) > 2 else None

def persona(m, n):
    look = n.get('look', 'boy')
    g = dict(id=n['id'], look=look if look in GENTE else 'boy', x=n['x'] + 0.5, y=n['y'] + 0.7,
             vista=VISTA.get(n.get('dir', 'down'), 'frente'), nombre=NOMBRE_LOOK.get(look, ''))
    if n.get('say'): g['dice'] = n['say']
    if n.get('script'): g['guion'] = n['script']
    if n.get('hideIf'): g['oculto_si'] = n['hideIf']
    if n.get('showIf'): g['muestra_si'] = n['showIf']
    if n.get('creature'): g['criatura'] = [n['creature'], n.get('lv', 30)]
    if n.get('move') == 'wander':
        r = vagar(m, n['x'], n['y'])
        if r: g['ruta'] = r; g['vel'] = 30
    if n.get('move') == 'look': g['mira'] = True
    tr = n.get('trainer')
    if tr:
        cls = tr.get('cls', ''); lv = max(p[1] for p in tr['party'])
        g['nombre'] = tr.get('name', g['nombre'])
        g['entrenador'] = dict(titulo=(cls + ' ' + tr.get('name', '')).strip(), equipo=tr['party'], ve=tr.get('sight', 3),
                               flag='tr_' + n['id'], intro=tr.get('intro', ['¡Luchemos!']), pierde=' '.join(tr.get('lose', ['¡Perdí!'])),
                               despues=' '.join(tr.get('after', ['Buen combate.'])), premio=int(CLASS_PAY.get(cls, 15)) * lv)
        if tr.get('flagOnWin'): g['entrenador']['flag_extra'] = tr['flagOnWin']
        for k in ('boss', 'double', 'rematch'):
            if k in tr: g['entrenador'][k] = tr[k]
    # las demás claves del juego (rutinas, regalos…) se guardan tal cual para la historia
    extra = {k: v for k, v in n.items() if k not in ('id', 'x', 'y', 'look', 'dir', 'say', 'script', 'hideIf', 'showIf', 'creature', 'lv', 'move', 'trainer')}
    if extra: g['js'] = extra
    return g

def salidas(m):
    out = []
    for w in m['warps']:
        s = dict(tile=[w['x'], w['y']], a=w['to'], llegada=pos(w['tx'], w['ty']) + [VISTA.get(w.get('dir', 'down'), 'frente')])
        if w.get('door'): s['puerta'] = True
        if w.get('mat'): s['tapete'] = True
        if w.get('dir'): s['dir'] = w['dir']
        out.append(s)
    for lado, e in (m.get('edges') or {}).items():
        out.append(dict(borde=lado, a=e['to'], d=e.get('d', 0)))
    return out

def convertir(mid):
    m = MAPS[mid]
    t = tipo(m)
    villa = mid == 'villa_musgo'
    if villa:
        V = json.load(open(os.path.join(ROOT, 'datos', 'villa.json')))
        deco, _ = V['deco'], None
        _, bloques = decorado(m, t)
        bloques = [b for b in bloques if b[6] != 'piedra' or b[7] != '#7c8a5c']
    else:
        deco, bloques = decorado(m, t)
    builds = []
    for b in m['buildings']:
        e = dict(x=b['x'], y=b['y'], w=b['w'], h=b['h'], sprite=ESTILO.get(b.get('style'), 'casa_a'), door=b.get('door', 2), estilo_js=b.get('style'))
        if b.get('to'): e['a'] = b['to']
        builds.append(e)
    enc = m.get('encounters') or {}
    L = dict(id=mid, nombre=m['name'], rows=m['rows'], w=m['w'], h=len(m['rows']), tw=TW, th=TH, tipo=t,
             interior=t == 'interior', cueva=t == 'cueva', oscuro=m.get('dark', 0), libres=LIBRES,
             suelo='suelo_villa' if villa else 'suelo_' + mid, musica=MUSICA.get(m.get('music'), 'pueblo'), musica_js=m.get('music'),
             fondo_js=m.get('bg'), volcan=bool(m.get('volcanic')), buildings=builds, deco=deco, bloques=bloques,
             pasto=rects(m['rows'], ','), salvajes=[[e['sp'], e['min'], e['max'], e['w']] + ([e.get('time') or e.get('weather')] if (e.get('time') or e.get('weather')) else []) for e in enc.get('list', [])],
             tasa=enc.get('rate', 0.1), salidas=salidas(m),
             carteles=[dict(x=s['x'] + 0.5, y=s['y'] + 0.8, texto=s['text'].replace('\n', ' · '), tile=[s['x'], s['y']]) for s in m['signs']],
             objetos=[dict(x=i['x'] + 0.5, y=i['y'] + 0.7, item=i['item'], n=i.get('qty', 1), flag=i['flag'], oculto=i.get('hidden', False)) for i in m['items']],
             gente=[persona(m, n) for n in m['npcs']], disparadores=m.get('triggers', []), padre=m.get('parent'))
    for k in ('arena', 'starters', 'pcs', 'shop'):
        if k in m: L[k] = m[k]
    if 'arena' in m:
        a = m['arena']
        L['centro_combate'] = [a['x'] + a.get('w', 1) / 2.0, a['y'] + a.get('h', 1) / 2.0] if isinstance(a, dict) and 'x' in a else None
    if villa:
        L['pozo'] = V.get('pozo')
        for b, vb in zip(L['buildings'], sorted(V['buildings'], key=lambda q: (q['y'], q['x']))):
            pass
        L['buildings'] = V['buildings']
        for vb in L['buildings']:   # puertas: el interior que toca según la posición
            for b in m['buildings']:
                if b['x'] == vb['x'] and b['y'] == vb['y'] and b.get('to'): vb['a'] = b['to']
    json.dump(L, open(os.path.join(OUT, mid + '.json'), 'w'), ensure_ascii=False)
    if not villa:
        img = pintar_exterior(m, deco) if t == 'exterior' else (pintar_cueva(m) if t == 'cueva' else pintar_interior(m))
        guardar_png(img, 'suelo_' + mid)
    return L

if __name__ == '__main__':
    ids = sys.argv[1:] or list(MAPS.keys())
    for mid in ids:
        L = convertir(mid)
        print('mapa', mid, L['tipo'], L['w'], 'x', L['h'], 'gente', len(L['gente']), 'deco', len(L['deco']), 'bloques', len(L['bloques']), 'salidas', len(L['salidas']))
