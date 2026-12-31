# Mapas jugables de Godot (prueba 6): Ruta 1 y Gimnasio de Villa Musgo, con los mismos planos de
# js/maps.js, y lo que pasa en cada mapa (gente, entrenadores, carteles, pasto alto, salidas).
# También agrega esos datos a Villa Musgo (datos/villa.json) sin tocar su plano ni sus árboles.
# Se corre con python3 (numpy, scipy, PIL); no necesita Blender: las sombras del suelo son
# manchas desplazadas según el sol, en vez de las calculadas en Blender para Villa Musgo.
import os, json, random
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, binary_erosion, binary_dilation, shift as nd_shift

ROOT = os.path.join(os.path.dirname(__file__), '..', 'godot')
TW, TH = 32, 20

def hexa(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])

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

def mask(rows, chars):
    return np.array([[1.0 if c in chars else 0.0 for c in r] for r in rows])

def up(m, blur=0.28):
    big = np.kron(m, np.ones((TH, TW)))
    return gaussian_filter(big, (TH * blur, TW * blur))

# ------------------------------------------------------------------ suelo de afuera (pasto y camino)
def pintar_campo(rows, deco, seed=5):
    """Mismo estilo que blender/suelo.py (Villa Musgo): pasto en tres tonos con trama, camino de tierra."""
    H, W = len(rows) * TH, len(rows[0]) * TW
    rng = np.random.default_rng(seed)
    ys, xs = np.mgrid[0:H, 0:W]
    bay = BAYER[ys % 4, xs % 4]
    path = (up(mask(rows, ':')) + (value_noise(W, H, 6, 1) - 0.5) * 0.35) > 0.48
    fm = up(mask(rows, 'T')) + (value_noise(W, H, 10, 2) - 0.5) * 0.3
    alto = up(mask(rows, ','), 0.18) > 0.45
    G = [hexa('#4f9a3c'), hexa('#62ad46'), hexa('#76bf50'), hexa('#8ccc5c')]
    n = value_noise(W, H, 40, 3) * 0.6 + value_noise(W, H, 12, 4) * 0.4 - fm * 0.35 - alto * 0.3
    lvl = np.clip((n * 4.2 - 1.2 + (bay - 0.5) * 0.55).astype(int), 0, 3)
    img = np.zeros((H, W, 3))
    for i in range(4): img[lvl == i] = G[i]
    for _ in range(int(W * H / 140)):
        x, y = rng.integers(2, W - 3), rng.integers(3, H - 2)
        if path[y, x]: continue
        img[y, x - 1] = img[y, x + 1] = G[0] * 0.92
        img[y - 1, x - 1] = img[y - 1, x + 1] = G[0]
        img[y - 2, x + 1] = G[3]
    for _ in range(int(W * H / 90)):
        x, y = rng.integers(0, W), rng.integers(0, H)
        if not path[y, x]: img[y, x] = G[3]
    fcol = [hexa('#f8f4f0'), hexa('#f4d040'), hexa('#f07a9a'), hexa('#b088e8')]
    for _ in range(int(W * H / 1800)):
        x, y = rng.integers(2, W - 2), rng.integers(2, H - 2)
        if path[y, x] or fm[y, x] > 0.4 or alto[y, x]: continue
        c = fcol[rng.integers(0, 4)]
        img[y, x] = c; img[y - 1, x] = c; img[y, x - 1] = c; img[y, x + 1] = c; img[y + 1, x] = c
        img[y, x] = hexa('#f8d848')
    P = [hexa('#b88a52'), hexa('#cfa466'), hexa('#ddb878'), hexa('#e8cc92')]
    pn = value_noise(W, H, 9, 7)
    plv = np.clip((pn * 3.2 - 0.6 + (bay - 0.5) * 0.6).astype(int), 1, 3)
    for i in range(4): img[path & (plv == i)] = P[i]
    inner = binary_erosion(path, iterations=1)
    img[path & ~inner] = P[0]
    img[binary_dilation(path, iterations=1) & ~path] = G[0] * 0.85
    ys_, xs_ = np.nonzero(inner)
    for _ in range(int(path.sum() / 60)):
        k = rng.integers(0, len(ys_)); y, x = ys_[k], xs_[k]
        img[y, x] = P[3]
        if x + 1 < W: img[y, x + 1] = P[0]
    # sombras: el sol viene del suroeste y las sombras caen hacia el noreste (arriba a la derecha)
    occ = np.zeros((H, W))
    for d in deco:
        if not d.get('solid'): continue
        r = 0.55 if d['k'].startswith(('arbol', 'pino')) else 0.3
        cx, cy = d['x'] * TW, d['y'] * TH
        occ += np.exp(-(((xs - cx) / (r * TW)) ** 2 + ((ys - cy) / (r * TH * 0.9)) ** 2))
    occ = nd_shift(np.clip(occ, 0, 1), (-0.55 * TH, 0.45 * TW), order=1)
    sh = (occ + (bay - 0.5) * 0.25) > 0.5
    img = np.where(sh[..., None], img * np.array([0.72, 0.78, 0.9]), img)
    img = np.where((fm > 0.55)[..., None], img * np.array([0.78, 0.84, 0.9]), img)
    return img

# ------------------------------------------------------------------ suelo del gimnasio
def pintar_gimnasio(rows):
    """Piso de tablas claras, alfombra verde desde la entrada hasta la líder y la arena marcada arriba."""
    H, W = len(rows) * TH, len(rows[0]) * TW
    ys, xs = np.mgrid[0:H, 0:W]
    bay = BAYER[ys % 4, xs % 4]
    M = [hexa('#a8784a'), hexa('#bd8c58'), hexa('#cfa06a'), hexa('#ddb27c')]
    tabla = (ys // 10)
    offs = (tabla * 37) % 64
    veta = value_noise(W, H, 7, 11)
    lv = np.clip(((veta * 2.4) + (tabla % 3) * 0.35 + (bay - 0.5) * 0.4).astype(int), 0, 3)
    img = np.zeros((H, W, 3))
    for i in range(4): img[lv == i] = M[i]
    img[(ys % 10) == 0] = M[0] * 0.8                     # junta entre tablas
    img[((xs + offs) % 64) == 0] = M[0] * 0.85           # cortes escalonados
    # arena (filas 1-8): pasto cuidado con borde de piedra y círculo blanco
    arena = np.zeros((H, W), bool)
    arena[1 * TH:9 * TH, 1 * TW:14 * TW] = True
    G = [hexa('#4f9a3c'), hexa('#62ad46'), hexa('#76bf50')]
    gn = value_noise(W, H, 14, 13)
    glv = np.clip((gn * 3.0 - 0.4 + (bay - 0.5) * 0.5).astype(int), 0, 2)
    for i in range(3): img[arena & (glv == i)] = G[i]
    borde = arena & ~binary_erosion(arena, iterations=4)
    img[borde] = hexa('#b8b0a0')
    img[borde & (((xs // 16) + (ys // 8)) % 2 == 0)] = hexa('#a49c8c')
    cx, cy = 7.5 * TW, 5.0 * TH
    rr = np.sqrt(((xs - cx) / (4.2 * TW)) ** 2 + ((ys - cy) / (3.0 * TH)) ** 2)
    img[arena & (np.abs(rr - 1.0) < 0.018)] = hexa('#eef4e0')
    img[arena & (np.abs(xs - cx) < 1.2) & (rr < 1.0)] = hexa('#eef4e0')
    # alfombra verde de la entrada a la arena, con borde dorado
    alf = (np.abs(xs - 7.5 * TW) < 1.1 * TW) & (ys > 9 * TH) & (ys < 19.6 * TH)
    img[alf] = hexa('#3e8a4a')
    img[alf & ((ys // 4 + xs // 4) % 2 == 0)] = hexa('#438f4f')
    rim = alf & ~binary_erosion(alf, iterations=2)
    img[rim] = hexa('#d8b848')
    # tapete de salida
    tap = (np.abs(xs - 7.5 * TW) < 0.6 * TW) & (ys > 19 * TH)
    img[tap] = hexa('#8a3a3a')
    # sombra suave junto a las paredes de arriba y de los lados
    pared = mask(rows, 'Z')
    occ = gaussian_filter(np.kron(pared, np.ones((TH, TW))), (TH * 0.5, TW * 0.4))
    img = img * (1.0 - np.clip(occ, 0, 1)[..., None] * 0.45)
    return img

def guardar_png(img, nombre):
    a = np.clip(img * 255, 0, 255).astype(np.uint8)
    p = os.path.join(ROOT, 'arte', 'tex3d', nombre + '.png')
    Image.fromarray(a, 'RGB').save(p)
    print('suelo', p, a.shape)

def rects(rows, ch):
    """Agrupa las casillas `ch` en rectángulos (cada mancha de pasto alto de los planos es un rectángulo)."""
    H, W = len(rows), len(rows[0])
    seen = set(); out = []
    for y in range(H):
        for x in range(W):
            if rows[y][x] != ch or (x, y) in seen: continue
            w = 0
            while x + w < W and rows[y][x + w] == ch: w += 1
            h = 0
            while y + h < H and all(rows[y + h][x + i] == ch for i in range(w)): h += 1
            for yy in range(y, y + h):
                for xx in range(x, x + w): seen.add((xx, yy))
            out.append([x, y, w, h])
    return out

def arboles(rows, seed):
    random.seed(seed)
    kinds = ['arbol1', 'arbol2', 'arbol3', 'arbol1', 'pino1', 'pino2']
    deco = []
    for y, r in enumerate(rows):
        for x, c in enumerate(r):
            if c == 'T':
                deco.append(dict(k=random.choice(kinds), x=x + 0.5 + random.uniform(-0.25, 0.25), y=y + 0.85 + random.uniform(-0.15, 0.1), solid=True))
            elif c == 'f':
                deco.append(dict(k='flores', x=x + 0.5, y=y + 0.7))
            elif c == '=':
                deco.append(dict(k='valla', x=x + 0.5, y=y + 0.75, solid=True))
            elif c == 'R':
                deco.append(dict(k='arbusto', x=x + 0.5, y=y + 0.8, solid=True))
            elif c == 'S':
                deco.append(dict(k='cartel', x=x + 0.5, y=y + 0.8, solid=True))
    return deco

# ------------------------------------------------------------------ Ruta 1
RUTA1 = [
    'TTTTTTTTT::TTTTTTTTT',
    'TTTTTTTTT::TTTTTTTTT',
    'TT.......::.,,,,,.TT',
    'TT.,,,,..::.,,,,,.TT',
    'TT.,,,,..::.......TT',
    'TT.,,,,...::......TT',
    'TT.........::.....TT',
    'TT=====....::==...TT',
    'TT.........::.....TT',
    'TTTT.......::...TTTT',
    'TTTT..,,,,.::.....TT',
    'TT....,,,,.::..R..TT',
    'TT....,,,,.::.....TT',
    'TT.S.......::.ff..TT',
    'TT.........::.....TT',
    'TT=========::=====TT',
    'TT.........::.....TT',
    'TT.,,,,,,..::.....TT',
    'TT.,,,,,,..::.,,,.TT',
    'TT.,,,,,,..::.,,,.TT',
    'TT.........::.,,,.TT',
    'TTTTT......::.....TT',
    'TTTTT.....::......TT',
    'TT........::...f..TT',
    'TT..,,,,..::......TT',
    'TT..,,,,..::..,,,.TT',
    'TT..,,,,..::..,,,.TT',
    'TT........::..,,,.TT',
    'TT.ff.....::......TT',
    'TT=====...::..====TT',
    'TT........::......TT',
    'TT..,,,...::...,,.TT',
    'TT..,,,...::...,,.TT',
    'TT........::......TT',
    'TTTTTTTTT::TTTTTTTTT',
    'TTTTTTTTT::TTTTTTTTT',
]

def ruta1():
    deco = arboles(RUTA1, 21)
    L = dict(id='ruta1', nombre='Ruta 1', rows=RUTA1, w=len(RUTA1[0]), h=len(RUTA1), tw=TW, th=TH,
             buildings=[], deco=deco, suelo='suelo_ruta1', musica='pueblo',
             inicio=[9.9, 2.4, 'frente'], pozo=None, centro_x=10.0,
             pasto=rects(RUTA1, ','),
             salvajes=[['rabin', 6, 8, 40], ['pipio', 6, 8, 35], ['larvita', 6, 8, 20], ['psiqui', 7, 8, 5]],
             salidas=[
                 dict(rect=[8.5, -1.0, 3.0, 1.4], a='villa', llegada=[14.9, 21.9, 'espalda']),
                 dict(rect=[8.5, 35.4, 3.0, 2.0], aviso='Al sur queda Pueblo Alba, donde empezó tu viaje. (En esta prueba el camino llega solo hasta aquí.)', vuelve=[9.9, 34.6, 'espalda']),
             ],
             carteles=[dict(x=3.5, y=13.8, texto='RUTA 1 · Norte: Villa Musgo · Sur: Pueblo Alba')],
             objetos=[dict(x=3.5, y=2.7, item='esfera', n=2, flag='obj_r1_a'), dict(x=16.5, y=30.7, item='pocion', n=1, flag='obj_r1_b')],
             gente=[
                 dict(id='r1_leo', look='youngster', x=7.5, y=23.7, vista='lado', nombre='Leo',
                      entrenador=dict(titulo='Joven Leo', equipo=[['rabin', 7], ['pipio', 7]], ve=4, flag='r1_leo',
                                      intro=['¡Eh, tú! ¡Mis ánimas están listas para luchar!'], pierde='¡Vaya! Eres muy bueno moviéndote.',
                                      despues='Esquivar en el momento justo es clave. ¡Aprieta el botón de esquivar cuando veas venir el golpe!', premio=240)),
                 dict(id='r1_sara', look='lass', x=14.5, y=10.7, vista='izq', nombre='Sara',
                      entrenador=dict(titulo='Chica Sara', equipo=[['pipio', 8], ['larvita', 7]], ve=4, flag='r1_sara',
                                      intro=['¡Te he visto venir! ¿Combatimos?'], pierde='¡Ay! Mis pobres ánimas…',
                                      despues='Si te alejas del rival, los ataques a distancia son muy útiles.', premio=280)),
                 dict(id='r1_chico', look='boy', x=13.5, y=33.7, vista='frente', nombre='Chico',
                      ruta=[[13.5, 33.7], [15.5, 33.7], [15.5, 32.9], [13.5, 32.9]], vel=30,
                      dice=['Si un ánima salvaje está debilitada, ¡es más fácil atraparla!', 'En combate contra una salvaje aparece el botón «Atrapar». Lanza una Esfera cuando le quede poca vida.']),
             ])
    return L

# ------------------------------------------------------------------ Gimnasio
GIM = ['ZZZZZZZZZZZZZZZ', 'ZjgggggggggggjZ', 'ZgggggggggggggZ', 'ZgggggggggggggZ', 'ZggggBgggBggggZ', 'ZgggggggggggggZ',
       'ZggggBgggBggggZ', 'ZgggggggggggggZ', 'ZjgggggggggggjZ', 'ZBBBBBBgBBBBBBZ', 'ZgggggggggggggZ', 'ZgggEgggggEgggZ',
       'ZgggggggggggggZ', 'ZgggggggggggggZ', 'ZgggEgggggEgggZ', 'ZgggggggggggggZ', 'ZgggggggggggggZ', 'ZjgggggggggggjZ',
       'ZgggggggggggggZ', 'ZggggggmggggggZ']

def gimnasio():
    deco = []
    for y, r in enumerate(GIM):
        for x, c in enumerate(r):
            if c == 'j':
                deco.append(dict(k='arbol3', x=x + 0.5, y=y + 0.8, solid=True, s=0.62))
            elif c == 'B':
                deco.append(dict(k='arbusto', x=x + 0.5, y=y + 0.8, solid=True, s=1.15))
            elif c == 'E':
                deco.append(dict(k='arbusto', x=x + 0.5, y=y + 0.8, solid=True, s=0.85))
                deco.append(dict(k='flores', x=x + 0.5, y=y + 0.95, s=1.0))
    # las cuatro plantas de la arena no tapan el combate: se quitan (en JS son decorado del piso)
    deco = [d for d in deco if not (d['k'] == 'arbusto' and d['y'] < 8)]
    L = dict(id='gimnasio', nombre='Gimnasio Musgo', rows=[r.replace('B', 'b') if i < 8 else r for i, r in enumerate(GIM)],
             w=len(GIM[0]), h=len(GIM), tw=TW, th=TH, buildings=[], deco=deco, suelo='suelo_gimnasio', interior=True,
             musica='pueblo', inicio=[7.5, 18.8, 'espalda'], pozo=None, pasto=[], salvajes=[], centro_combate=[7.5, 5.0],
             salidas=[dict(rect=[6.5, 19.55, 2.0, 1.0], a='villa', llegada=[14.5, 7.7, 'frente'])],
             carteles=[], objetos=[],
             gente=[
                 dict(id='hiedra', look='hiedra', x=7.5, y=2.7, vista='frente', nombre='Hiedra',
                      entrenador=dict(titulo='Líder Hiedra', equipo=[['semillin', 9], ['hongui', 10], ['hojardo', 12]], ve=0, flag='medalla_raiz', lider=True,
                                      intro=['Bienvenido al Gimnasio Musgo. Soy Hiedra.', 'Mis ánimas crecen despacio, pero sus raíces son profundas.', '¡Veamos si tienes la paciencia de un verdadero entrenador!'],
                                      pierde='Has florecido ante mis ojos… Te has ganado la MEDALLA RAÍZ.',
                                      despues='Mi trabajador ya puede mover el árbol caído de la Ruta 2. Vuelve cuando quieras: estas raíces siempre te esperan.', premio=1200)),
                 dict(id='g1_flor', look='lass', x=2.5, y=12.7, vista='lado', nombre='Flor',
                      entrenador=dict(titulo='Jardinera Flor', equipo=[['larvita', 9], ['crisalix', 10]], ve=5, flag='g1_flor',
                                      intro=['¡Las plantas de este gimnasio crecen fuertes!'], pierde='¡Me has podado!',
                                      despues='Hiedra usa Esporas: cuando veas la marca en el suelo, ¡apártate!', premio=360)),
                 dict(id='g1_olmo', look='boy', x=12.5, y=15.7, vista='izq', nombre='Olmo',
                      entrenador=dict(titulo='Jardinero Olmo', equipo=[['rabin', 9], ['larvita', 10]], ve=5, flag='g1_olmo',
                                      intro=['¡No llegarás hasta Hiedra!'], pierde='Arrancado de raíz…',
                                      despues='El Fuego, el Viento y los Bichos son eficaces contra la Planta.', premio=360)),
                 dict(id='g1_guia', look='guide', x=5.5, y=18.7, vista='lado', nombre='Guía', cura=True,
                      dice=['¡Hola, aspirante! La líder Hiedra usa ánimas de PLANTA. El Fuego, el Viento y los Bichos son eficaces contra ellas.',
                            'Sus Esporas aturden: cuando veas el círculo en el suelo, ¡apártate!']),
             ])
    return L

# ------------------------------------------------------------------ Villa Musgo (solo lo jugable)
def villa():
    p = os.path.join(ROOT, 'datos', 'villa.json')
    L = json.load(open(p))
    L.update(id='villa', nombre='Villa Musgo', suelo='suelo_villa', musica='pueblo', inicio=[24.5, 20.6, 'frente'],
             pozo=[19.2, 16.6], pasto=[[16.0, 17.0, 4.2, 3.4]], centro_pasto=[16.4, 18.9], centro_combate=[14.5, 10.8],
             salvajes=[[k, 4, 7, 1] for k in ['rabin', 'pipio', 'larvita', 'hongui', 'semillin', 'voltin', 'brisin', 'guijin', 'umbrin', 'murcin', 'psiqui', 'escamin']],
             salidas=[
                 dict(rect=[13.6, 23.4, 2.8, 1.0], a='ruta1', llegada=[9.9, 2.4, 'frente']),
                 dict(rect=[28.6, 11.6, 1.6, 1.8], aviso='Un árbol caído bloquea la Ruta 2.', aviso_flag='medalla_raiz',
                      aviso_si='El árbol de la Ruta 2 ya no está, pero el camino aún no está listo en esta prueba.', vuelve=[27.6, 12.6, 'izq']),
             ],
             carteles=[dict(x=17.5, y=8.3, texto='GIMNASIO DE VILLA MUSGO · Líder: Hiedra · «La paciencia de las raíces.»'),
                       dict(x=17.5, y=21.3, texto='VILLA MUSGO · Un rincón verde y tranquilo.')],
             objetos=[],
             gente=[
                 dict(id='abuela', look='abuela', x=9.5, y=15.9, vista='frente', nombre='Abuela Rosa',
                      dice=['¡Qué alegría verte! El pasto alto junto al pozo está lleno de ánimas salvajes.', 'Si tu ánima se cansa, el agua del pozo la deja como nueva.',
                            'Las ánimas de tipo Fuego derriten a las de Planta. Hiedra, la líder del gimnasio, usa ánimas de Planta.']),
                 dict(id='nino', look='nino', x=11.5, y=8.7, vista='lado', nombre='Tito',
                      ruta=[[11.5, 8.8], [9.6, 8.8], [9.6, 8.3], [10.9, 8.3], [10.9, 8.8]], vel=40,
                      dice=['¡Tomás dice que nadie le gana! Está frente al gimnasio.', '¡Cuando sea mayor quiero ser líder de gimnasio!']),
                 dict(id='chica', look='chica', x=23.0, y=14.5, vista='izq', nombre='Clara',
                      ruta=[[23.0, 14.5], [26.0, 14.5], [26.0, 13.6], [22.0, 13.6]], vel=34,
                      dice=['¿Sabías que puedes esquivar justo antes del golpe? Si lo haces a tiempo, todo va más lento.', 'Al sur está la Ruta 1. Dicen que hay entrenadores esperando en el camino.']),
                 dict(id='tomas', look='tomas', x=17.1, y=9.3, vista='frente', nombre='Tomás',
                      entrenador=dict(titulo='Tomás', equipo=[['burbujo', 8]], ve=0, flag='tomas',
                                      intro=['¿Tú también tienes un ánima? ¡Mi Burbujo y yo te retamos!'], pierde='¡Qué combate! Tu ánima es increíble.',
                                      despues='¡Hiedra te espera en el gimnasio! Si quieres entrenar antes, la Ruta 1 está al sur.', premio=300,
                                      despues_medalla='¡¿Le ganaste a Hiedra?! Mi Burbujo y yo vamos a entrenar el doble. ¡La próxima vez no te será tan fácil!')),
                 dict(id='obrero', look='worker', x=27.4, y=12.7, vista='izq', nombre='Obrero', oculto_si='medalla_raiz',
                      dice=['Un árbol caído bloquea la Ruta 2.', 'La líder Hiedra sabe cómo moverlo… pero solo ayuda a quien gana su medalla.']),
             ])
    for b in L['buildings']:
        if b['sprite'] == 'gimnasio':
            b['a'] = 'gimnasio'
    return L

if __name__ == '__main__':
    for L in (ruta1(), gimnasio()):
        json.dump(L, open(os.path.join(ROOT, 'datos', L['id'] + '.json'), 'w'), ensure_ascii=False, indent=1)
        print('mapa', L['id'], L['w'], 'x', L['h'], 'pasto', len(L['pasto']), 'deco', len(L['deco']))
    V = villa()
    json.dump(V, open(os.path.join(ROOT, 'datos', 'villa.json'), 'w'), ensure_ascii=False, indent=1)
    R = ruta1()
    guardar_png(pintar_campo(R['rows'], R['deco']), 'suelo_ruta1')
    G = gimnasio()
    guardar_png(pintar_gimnasio(G['rows']), 'suelo_gimnasio')
