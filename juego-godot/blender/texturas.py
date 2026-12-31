# Texturas en pixel art para el pueblo en 3D (prueba 4). 32 píxeles por casilla, como los
# personajes. Salen a godot/arte/tex3d/. Se usan con filtro "nearest" (píxel nítido).
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))

OUT = os.path.join(os.path.dirname(__file__), '..', 'godot', 'arte', 'tex3d')
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(4)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0

def hx(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255.0

def save(img, name):
    img = np.clip(img, 0, 1)
    if img.shape[2] == 3:
        img = np.concatenate([img, np.ones(img.shape[:2] + (1,))], -1)
    Image.fromarray((img * 255 + 0.5).astype(np.uint8), 'RGBA').save(os.path.join(OUT, name + '.png'))

def tnoise(W, H, cell, seed):
    """Ruido suave que se repite sin costura (para texturas en mosaico)."""
    r = np.random.default_rng(seed)
    gw, gh = max(1, W // cell), max(1, H // cell)
    g = r.random((gh, gw))
    ys, xs = np.mgrid[0:H, 0:W]
    fx, fy = xs / cell, ys / cell
    x0, y0 = fx.astype(int), fy.astype(int)
    tx, ty = fx - x0, fy - y0
    tx = tx * tx * (3 - 2 * tx); ty = ty * ty * (3 - 2 * ty)
    a = g[y0 % gh, x0 % gw]; b = g[y0 % gh, (x0 + 1) % gw]
    c = g[(y0 + 1) % gh, x0 % gw]; d = g[(y0 + 1) % gh, (x0 + 1) % gw]
    return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty

def bands(val, pal, W, H, dither=0.5):
    ys, xs = np.mgrid[0:H, 0:W]
    lv = np.clip((val * len(pal) + (BAYER[ys % 4, xs % 4] - 0.5) * dither).astype(int), 0, len(pal) - 1)
    img = np.zeros((H, W, 3))
    for i, c in enumerate(pal):
        img[lv == i] = c
    return img

def shade(c, k):
    return np.clip(np.asarray(c) * k, 0, 1)

# ---------------------------------------------------------------- paredes
def yeso(name, base):
    W = H = 64
    n = tnoise(W, H, 16, 1) * 0.6 + tnoise(W, H, 4, 2) * 0.4
    b = hx(base)
    img = bands(n, [shade(b, 0.9), shade(b, 0.95), b, shade(b, 1.03)], W, H, 0.7)
    for _ in range(5):   # grietitas
        x, y = rng.integers(0, W), rng.integers(0, H)
        for k in range(rng.integers(2, 5)):
            img[(y + k) % H, (x + k // 2) % W] = shade(b, 0.82)
    save(img, name)

def tablas(name, base, horizontal=True, board=8):
    W = H = 64
    b = hx(base)
    img = np.zeros((H, W, 3)) + b
    n = tnoise(W, H, 8, 3)
    for y in range(H):
        row = y // board
        k = y % board
        off = (row * 23) % W
        for x in range(W):
            v = 0.97 + 0.06 * n[y, (x + off) % W] + (0.02 if row % 3 == 0 else (-0.02 if row % 3 == 1 else 0))
            if k == 0: v = 1.08         # canto iluminado
            if k == board - 1: v = 0.72 # sombra bajo la tabla
            if k == board - 2: v *= 0.92
            if (x + off) % 48 == 0 and k not in (0, board - 1): v = 0.78   # junta
            img[y, x] = shade(b, v)
    for _ in range(6):  # nudos
        x, y = rng.integers(0, W), rng.integers(0, H)
        if y % board not in (0, board - 1):
            img[y, x] = shade(b, 0.75)
    if not horizontal:
        img = np.transpose(img, (1, 0, 2))[:, ::-1]
    save(img, name)

def tejas(name, base, moss=0.0):
    W = H = 64
    b = hx(base)
    img = np.zeros((H, W, 3))
    rh = 8
    n = tnoise(W, H, 16, 5)
    for y in range(H):
        row = y // rh
        k = y % rh
        off = 6 if row % 2 else 0
        for x in range(W):
            v = 0.96 + 0.1 * n[y, x]
            if k == 0: v = 1.12
            elif k == 1: v = 1.04
            elif k >= rh - 2: v = 0.7
            if ((x + off) % 12 == 0) and k < rh - 2: v = 0.66
            img[y, x] = shade(b, v)
    if moss > 0:
        m = tnoise(W, H, 10, 9) * 0.7 + tnoise(W, H, 4, 10) * 0.3
        ys, xs = np.mgrid[0:H, 0:W]
        mm = m + (BAYER[ys % 4, xs % 4] - 0.5) * 0.12 > 1.0 - moss
        g1, g2 = hx('#6fae4a'), hx('#94c860')
        img[mm] = np.where((ys[mm] % rh < 2)[:, None], g2, g1)
    save(img, name)

def piedra(name, base='#9a968c'):
    W, H = 64, 32
    b = hx(base)
    img = np.zeros((H, W, 3)) + shade(b, 0.55)   # mortero
    y = 0
    r = np.random.default_rng(7)
    while y < H:
        h = int(r.integers(7, 11))
        x = int(r.integers(-8, 0))
        while x < W:
            w = int(r.integers(9, 17))
            v = r.uniform(0.85, 1.1)
            for yy in range(y + 1, min(H, y + h)):
                for xx in range(x + 1, x + w):
                    img[yy, xx % W] = shade(b, v * (1.12 if yy == y + 1 else (0.8 if yy == y + h - 1 else 1.0)))
            x += w
        y += h
    save(img, name)

# ---------------------------------------------------------------- piezas
def puerta(name, w, h, wood='#7a4a2a', double=False, glass=False):
    b = hx(wood)
    img = np.zeros((h, w, 4)); img[..., 3] = 1
    img[..., :3] = shade(b, 0.55)
    for y in range(2, h):
        for x in range(2, w - 2):
            plank = (x - 2) // 5
            v = 1.0 + (0.06 if plank % 2 else -0.03)
            if (x - 2) % 5 == 4: v = 0.75
            img[y, x, :3] = shade(b, v)
    for y in (int(h * 0.3), int(h * 0.75)):
        img[y:y + 2, 2:w - 2, :3] = shade(b, 0.6)
        img[y, 2:w - 2, :3] = shade(b, 1.15)
    if double:
        img[2:, w // 2 - 1:w // 2 + 1, :3] = shade(b, 0.45)
        kx = [w // 2 - 3, w // 2 + 2]
    else:
        kx = [w - 6]
    for x in kx:
        img[h // 2:h // 2 + 2, x:x + 2, :3] = hx('#f0c040')
    if glass:
        img[5:int(h * 0.28), 5:w - 5, :3] = hx('#7aa8c8')
        img[5:7, 5:w - 5, :3] = hx('#c8e4f0')
    img[0:2, :, :3] = shade(b, 0.4)
    save(img, name)

def ventana(name, frame='#f4f0e8', shutters=None, flowers=True):
    w, h = 32, 38
    img = np.zeros((h, w, 4))
    f = hx(frame)
    def rect(x0, y0, x1, y1, c, a=1):
        img[y0:y1, x0:x1, :3] = c; img[y0:y1, x0:x1, 3] = a
    rect(4, 0, 28, 30, f)
    rect(6, 2, 26, 28, hx('#5a86b0'))
    # brillo diagonal en el vidrio
    for k in range(18):
        for d in range(3):
            x, y = 8 + k, 25 - k - d
            if 6 <= x < 26 and 2 <= y < 28: img[y, x, :3] = hx('#a8d0ec')
    rect(6, 2, 26, 4, hx('#3a5a80'))
    rect(15, 2, 17, 28, f); rect(6, 14, 26, 16, f)
    if shutters:
        s = hx(shutters)
        for x0 in (0, 28):
            rect(x0, 0, x0 + 4, 30, s)
            for y in range(2, 30, 4): rect(x0, y, x0 + 4, y + 1, shade(s, 0.7))
    rect(3, 28, 29, 31, shade(f, 0.8))
    if flowers:
        rect(4, 32, 28, 38, hx('#8a5430')); rect(4, 32, 28, 33, hx('#a86a40'))
        r = np.random.default_rng(hash(name) % 1000)
        for x in range(5, 27, 2):
            y = 30 + int(r.integers(0, 2))
            c = [hx('#e84a5a'), hx('#f4d040'), hx('#f8f4f0'), hx('#f07ab0')][int(r.integers(0, 4))]
            rect(x, y, x + 2, y + 2, c)
            rect(x, y + 2, x + 1, 32, hx('#4a8a3a'))
    save(img, name)

def toldo(name, col):
    w, h = 64, 24
    img = np.zeros((h, w, 4))
    c1, c2 = hx(col), hx('#f6f2ea')
    for y in range(h):
        for x in range(w):
            c = c1 if (x // 8) % 2 == 0 else c2
            v = 1.0 - 0.25 * (y / h)
            # festón abajo
            sx = x % 8
            if y >= h - 4 and (sx - 3.5) ** 2 / 16 + (y - (h - 4)) ** 2 / 16 > 1:
                continue
            img[y, x, :3] = shade(c, v); img[y, x, 3] = 1
    img[0:2, :, :3] = shade(c1, 0.7)
    save(img, name)

def letrero(name):
    w, h = 96, 32
    img = np.zeros((h, w, 4)); img[..., 3] = 1
    img[..., :3] = hx('#efe6d2')
    img[0:2] = img[-2:] = [*hx('#7a6a50'), 1]
    img[:, 0:2] = img[:, -2:] = [*hx('#7a6a50'), 1]
    ys, xs = np.mgrid[0:h, 0:w]
    e = ((xs - 48) / 22.0) ** 2 + ((ys - 16) / 9.0) ** 2
    img[e < 1, :3] = hx('#3e9a3a')
    img[(e < 1) & (ys < 14), :3] = hx('#62c050')
    img[(abs(ys - 16) < 1) & (abs(xs - 48) < 18), :3] = hx('#2a6a2a')
    save(img, name)

def madera(name, base='#8a5a34'):
    tablas(name, base, horizontal=False, board=6)

# ---------------------------------------------------------------- suelo de afuera y fondo
def pasto(name):
    W, H = 64, 40   # 2×2 casillas (32 px por casilla a lo ancho, 20 a lo hondo, como el suelo del pueblo)
    G = [hx('#4f9a3c'), hx('#62ad46'), hx('#76bf50'), hx('#8ccc5c')]
    n = tnoise(W, H, 16, 3) * 0.6 + tnoise(W, H, 8, 4) * 0.4
    img = bands(n * 0.9, G, W, H, 0.55)
    r = np.random.default_rng(2)
    for _ in range(18):
        x, y = int(r.integers(1, W - 1)), int(r.integers(2, H))
        img[y, x - 1] = img[y, x + 1] = G[0] * 0.92; img[y - 1, x - 1] = img[y - 1, x + 1] = G[0]
    for _ in range(26):
        img[int(r.integers(0, H)), int(r.integers(0, W))] = G[3]
    save(img, name)
    # versión de sotobosque, más oscura y fría
    save(img * np.array([0.62, 0.7, 0.72]), name + '_bosque')

def fondo(name):
    """Panorama lejano: cielo de tarde, nubes, montañas azules y colinas con bosque."""
    W, H = 640, 200
    ys, xs = np.mgrid[0:H, 0:W]
    bay = BAYER[ys % 4, xs % 4]
    t = ys / H
    top, hor = hx('#6aa8e0'), hx('#f4e2c0')
    sky = top[None, None] * (1 - t[..., None] ** 0.8) + hor[None, None] * (t[..., None] ** 0.8)
    q = 1 / 14.0
    img = np.floor(sky / q + bay[..., None] - 0.5) * q
    # nubes: manchas de ruido recortadas, con base en sombra
    cl = tnoise(W, H, 40, 11) * 0.65 + tnoise(W, H, 12, 12) * 0.35
    cl = cl - (np.abs(t - 0.3) * 1.4)
    c_on = cl + (bay - 0.5) * 0.08 > 0.42
    img[c_on] = hx('#fbf6ee')
    c_sh = c_on & ~np.roll(c_on, 3, 0)
    img[c_on & (cl < 0.47)] = hx('#e2dcea')
    def ridge(base_y, amp, cell, seed, col, snow=None):
        h = tnoise(W, 1, cell, seed)[0] * 0.7 + tnoise(W, 1, cell // 3 + 1, seed + 1)[0] * 0.3
        top_y = base_y - h * amp
        m = ys >= top_y[None, :]
        img[m] = hx(col)
        if snow:
            depth = np.clip((h - 0.45) * amp * 0.3, 0, None)          # más nieve cuanto más alto el pico
            sm = m & (ys < top_y[None, :] + depth[None, :] + (bay - 0.5) * 3)
            img[sm] = hx(snow)
        # borde iluminado
        edge = m & ~np.roll(m, 1, 0)
        img[edge] = np.clip(hx(col) * 1.12, 0, 1)
    ridge(150, 90, 70, 21, '#9fb4d4', '#eef2f8')
    ridge(160, 55, 50, 23, '#8aa2c4')
    ridge(176, 40, 30, 25, '#7a9a9c')
    # colinas con copas de árboles cerca del pie
    h = tnoise(W, 1, 24, 27)[0]
    tops = 186 - h * 22
    for x in range(W):
        bump = 3 * abs(np.sin(x * 0.55)) + 2 * abs(np.sin(x * 0.23 + 1))
        y0 = int(tops[x] - bump)
        img[y0:, x] = hx('#5f8a5a')
        img[y0, x] = hx('#79a46a')
    save(img, name)

def brillo(name):
    """Halo radial para luces (se suma)."""
    s = 64
    ys, xs = np.mgrid[0:s, 0:s]
    r = np.sqrt((xs - s / 2 + 0.5) ** 2 + (ys - s / 2 + 0.5) ** 2) / (s / 2)
    a = np.clip(1 - r, 0, 1) ** 2.2
    img = np.zeros((s, s, 4)); img[..., :3] = 1; img[..., 3] = a
    save(img, name)

def sombra(name):
    s = 32
    ys, xs = np.mgrid[0:s, 0:s]
    r = np.sqrt((xs - s / 2 + 0.5) ** 2 + (ys - s / 2 + 0.5) ** 2) / (s / 2)
    a = np.clip(1 - r, 0, 1) ** 0.8 * 0.55
    img = np.zeros((s, s, 4)); img[..., :3] = hx('#14202a'); img[..., 3] = a
    save(img, name)

if __name__ == '__main__':
    yeso('yeso', '#d8d0c2')
    tablas('tablas_cafe', '#d4b48a')
    tablas('tablas_verde', '#c8d4bc')
    tablas('tablas_gym', '#c4b498', horizontal=False, board=8)
    tejas('tejas_rojo', '#d8483e')
    tejas('tejas_azul', '#3a6ed0')
    tejas('tejas_cafe', '#a8743c', moss=0.25)
    tejas('tejas_verde', '#4e9a48', moss=0.3)
    tejas('tejas_gym', '#3f8a3e', moss=0.12)
    piedra('piedra')
    piedra('piedra_clara', '#c8c2b4')
    puerta('puerta_doble', 44, 74, double=True, glass=True)
    puerta('puerta', 32, 70)
    puerta('puerta_gym', 44, 84, wood='#2e6a3a', double=True, glass=True)
    ventana('ventana')
    ventana('ventana_verde', shutters='#3e7a46')
    ventana('ventana_roja', frame='#f4f0e8', shutters='#9a4a3a')
    toldo('toldo_rojo', '#d8483e')
    toldo('toldo_azul', '#3a6ed0')
    letrero('letrero_gym')
    madera('madera')
    madera('madera_clara', '#b08454')
    pasto('pasto')
    fondo('fondo')
    brillo('brillo')
    sombra('sombra')
    print('texturas listas:', len(os.listdir(OUT)))

# ---------------------------------------------------------------- efectos de ataques (prueba 5)
def _radial(s, cx=None, cy=None):
    ys, xs = np.mgrid[0:s, 0:s]
    cx = s / 2 - 0.5 if cx is None else cx
    cy = s / 2 - 0.5 if cy is None else cy
    return np.sqrt((xs - cx) ** 2 + (ys - cy) ** 2) / (s / 2), xs, ys

def _rgba(rgb, a):
    img = np.zeros(a.shape + (4,)); img[..., :3] = rgb; img[..., 3] = np.clip(a, 0, 1)
    return img

def fx_textures():
    # brillo suave (base de casi todo: se tiñe con el color de la partícula)
    r, xs, ys = _radial(64)
    save(_rgba(1.0, np.clip(1 - r, 0, 1) ** 2.0), 'fx_glow')
    # chispa: estrella de 4 puntas nítida con centro
    r, xs, ys = _radial(32)
    dx, dy = np.abs(xs - 15.5) / 16, np.abs(ys - 15.5) / 16
    star = np.clip(1 - (dx * 7 * dy * 7) ** 0.5 - r * 0.9, 0, 1) + np.clip(1 - r * 2.2, 0, 1)
    save(_rgba(1.0, np.clip(star, 0, 1) ** 1.2), 'fx_chispa')
    # estrella de impacto de 8 puntas
    s = 128
    r, xs, ys = _radial(s)
    ang = np.arctan2(ys - s / 2, xs - s / 2)
    spikes = 0.35 + 0.65 * np.abs(np.cos(ang * 4)) ** 6 + 0.25 * np.abs(np.cos(ang * 4 + np.pi / 4)) ** 10
    a = np.clip((spikes - r) * 3.0, 0, 1)
    save(_rgba(1.0, a), 'fx_impacto')
    # llama: 8 cuadros de 32×32 (lengua de fuego que sube y se apaga), en blanco: se tiñe
    W = 32
    sheet = np.zeros((32, W * 8, 4))
    rr = np.random.default_rng(31)
    for f in range(8):
        k = f / 7.0
        ys, xs = np.mgrid[0:32, 0:32]
        cx = 16 + np.sin(ys * 0.35 + f) * (1.5 + k * 2)
        h = 26 - k * 12
        top = 30 - h
        wid = 9 * (1 - k * 0.55) * np.clip((ys - top) / h, 0, 1) ** 0.6 * np.clip((31 - ys) / 6, 0, 1) ** 0.4
        d = np.abs(xs - cx) / np.maximum(wid, 0.01)
        a = np.clip(1.2 - d, 0, 1) * (ys > top)
        a *= (1 - k * 0.5)
        n = tnoise(32, 32, 6, 40 + f)
        a = np.clip(a * (0.75 + n * 0.5), 0, 1)
        core = np.clip(1.4 - d * 1.6, 0, 1) * (ys > top + h * 0.35)
        img = np.zeros((32, 32, 4))
        img[..., :3] = (0.75 + 0.25 * core)[..., None]
        img[..., 3] = a
        sheet[:, f * W:(f + 1) * W] = img
    save(sheet, 'fx_llama')
    # humo: bola suave con ruido
    s = 64
    r, xs, ys = _radial(s)
    n = tnoise(s, s, 12, 50) * 0.6 + tnoise(s, s, 5, 51) * 0.4
    a = np.clip((1 - r) * 1.6 - (1 - n) * 0.7, 0, 1) ** 1.2
    save(_rgba(np.clip(0.75 + n[..., None] * 0.3, 0, 1), a), 'fx_humo')
    # burbuja: aro translúcido con brillo
    s = 48
    r, xs, ys = _radial(s)
    rim = np.exp(-((r - 0.86) / 0.09) ** 2)
    fill = np.clip(1 - r, 0, 1) * 0.18
    hl = np.exp(-(((xs - 16) / 5.0) ** 2 + ((ys - 15) / 3.5) ** 2)) * 1.0
    hl2 = np.exp(-(((xs - 31) / 2.5) ** 2 + ((ys - 33) / 2.0) ** 2)) * 0.6
    a = np.clip(rim * 0.85 + fill + hl + hl2, 0, 1) * (r < 1.0)
    col = np.zeros((s, s, 3)) + hx('#bfe6ff')
    col = col * (1 - (hl + hl2)[..., None].clip(0, 1)) + (hl + hl2)[..., None].clip(0, 1)
    save(_rgba(col, a), 'fx_burbuja')
    # gota
    s = 16
    r, xs, ys = _radial(s)
    a = np.clip((1 - r) * 2.5, 0, 1)
    col = np.zeros((s, s, 3)) + hx('#8fd0ff')
    col[(xs < 7) & (ys < 7) & (r < 0.6)] = 1.0
    save(_rgba(col, a), 'fx_gota')
    # aro (ondas en el suelo)
    s = 128
    r, xs, ys = _radial(s)
    a = np.exp(-((r - 0.82) / 0.07) ** 2) + np.exp(-((r - 0.82) / 0.2) ** 2) * 0.3
    save(_rgba(1.0, np.clip(a, 0, 1) * (r < 1)), 'fx_anillo')
    # chorro de agua: vetas que se repiten a lo largo (u) y perfil suave a lo ancho (v)
    W, H = 128, 32
    ys, xs = np.mgrid[0:H, 0:W]
    v = (ys + 0.5) / H
    prof = np.clip(1 - np.abs(v - 0.5) * 2, 0, 1) ** 0.7
    streak = tnoise(W, H, 16, 60) * 0.5 + tnoise(W, H, 6, 61) * 0.5
    streak = np.roll(streak, 0, 1)
    core = np.clip(1 - np.abs(v - 0.5) * 5, 0, 1)
    lum = np.clip(0.45 + streak * 0.6 + core * 0.5, 0, 1)
    col = hx('#3a8ae8')[None, None] * (1 - lum[..., None]) + np.array([0.85, 0.96, 1.0])[None, None] * lum[..., None]
    save(_rgba(col, prof * (0.6 + 0.4 * streak)), 'fx_agua')
    # tajo: u = largo (0 cola → 1 punta), v = ancho; núcleo blanco con borde de color (se tiñe)
    W, H = 128, 32
    ys, xs = np.mgrid[0:H, 0:W]
    u = (xs + 0.5) / W
    v = (ys + 0.5) / H
    width = np.sin(np.clip(u, 0, 1) * np.pi) ** 0.6
    d = np.abs(v - 0.5) * 2 / np.maximum(width, 0.02)
    a = np.clip(1 - d, 0, 1) ** 0.8 * np.clip(u * 1.5, 0, 1)
    lum = np.clip(1 - d * 1.8, 0, 1)
    save(_rgba(np.clip(0.55 + lum[..., None] * 0.45, 0, 1), a), 'fx_tajo')

def fx_textures2():
    """Texturas para la galería de ataques (prueba 6): hoja, roca, rayo, espiral y runa."""
    # hoja: elipse con nervio central, blanca para teñirla
    s = 32
    ys, xs = np.mgrid[0:s, 0:s]
    u = (xs - 15.5) / 15.5; v = (ys - 15.5) / 15.5
    a = np.clip((1 - (u ** 2 / 0.95 + (v / 0.45) ** 2 * (1 + 0.3 * u))) * 4, 0, 1)
    rib = np.exp(-(v / 0.06) ** 2) * (np.abs(u) < 0.9)
    lum = 0.8 + 0.2 * (1 - np.abs(v)) - rib * 0.25
    save(_rgba(np.clip(lum, 0, 1)[..., None] * np.ones(3), a), 'fx_hoja')
    # roca: pedazo facetado con luz arriba a la izquierda, en color
    s = 32
    rr = np.random.default_rng(7)
    ang = np.arctan2(ys - 15.5, xs - 15.5)
    r = np.hypot(xs - 15.5, ys - 15.5) / 15.5
    edge = 0.78 + 0.18 * np.cos(ang * 3 + 0.6) + 0.06 * np.cos(ang * 7)
    a = np.clip((edge - r) * 12, 0, 1)
    face = np.floor((ang + np.pi) / (2 * np.pi) * 5) / 5
    lit = np.clip(0.55 + 0.35 * np.cos(ang + 2.4) * (r > 0.35) + 0.15 * (r < 0.35), 0, 1)
    n = tnoise(s, s, 4, 70)
    base = hx('#9a7a52')
    col = base[None, None] * (0.6 + 0.6 * lit[..., None]) * (0.9 + 0.2 * n[..., None]) + face[..., None] * 0.03
    rim = (a > 0) & (np.clip((edge - r) * 12, 0, 1) < 0.9)
    col[rim] = hx('#3a2a1e')
    save(_rgba(np.clip(col, 0, 1), a), 'fx_roca')
    # rayo: u = largo, v = ancho; núcleo blanco muy fino con halo (para cintas)
    W, H = 64, 32
    ys2, xs2 = np.mgrid[0:H, 0:W]
    v2 = np.abs((ys2 + 0.5) / H - 0.5) * 2
    core = np.clip(1 - v2 * 5, 0, 1)
    halo = np.clip(1 - v2, 0, 1) ** 2.5
    save(_rgba(np.clip(0.6 + core[..., None] * 0.4, 0, 1), np.clip(core + halo * 0.7, 0, 1)), 'fx_rayo')
    # espiral: brazos curvos para remolinos y tornados vistos desde arriba
    s = 128
    ys3, xs3 = np.mgrid[0:s, 0:s]
    r3 = np.hypot(xs3 - 63.5, ys3 - 63.5) / 63.5
    a3 = np.arctan2(ys3 - 63.5, xs3 - 63.5)
    arms = np.cos(3 * a3 + r3 * 9.0) * 0.5 + 0.5
    a = arms ** 3 * np.clip(r3 * 3, 0, 1) * np.clip((1 - r3) * 4, 0, 1)
    save(_rgba(1.0, np.clip(a, 0, 1)), 'fx_espiral')
    # runa: círculo con marcas, para la mente y lo místico
    r4 = r3; a4 = a3
    ring = np.exp(-((r4 - 0.88) / 0.035) ** 2) + np.exp(-((r4 - 0.7) / 0.025) ** 2)
    ticks = (np.abs(np.cos(a4 * 6)) > 0.96) * ((r4 > 0.7) & (r4 < 0.88)) * 1.0
    tri = np.zeros_like(r4)
    for k in range(3):
        th = k * 2 * np.pi / 3 - np.pi / 2
        nx, ny = np.cos(th), np.sin(th)
        d = (xs3 - 63.5) / 63.5 * nx + (ys3 - 63.5) / 63.5 * ny
        tri += np.exp(-((d + 0.35) / 0.025) ** 2) * (r4 < 0.7)
    save(_rgba(1.0, np.clip(ring + ticks + tri * 0.8, 0, 1)), 'fx_runa')

if __name__ == '__main__':
    fx_textures()
    fx_textures2()
    print('efectos listos')
