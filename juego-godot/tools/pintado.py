#!/usr/bin/env python3
"""Arte «pintado» (prueba de estilo): árboles, arbustos, flores y pasto hechos con pinceladas, y
texturas de detalle del suelo que se repiten. Estilo acogedor: verdes saturados y cálidos, luz desde
arriba a la izquierda, sombras verde azuladas, sin contorno negro.

Los dibujos salen 4 veces más grandes que los de pixel art (arte/props) y con el mismo encuadre, así
el juego los pone en el mismo lugar y tamaño. Uso: python3 tools/pintado.py (desde juego-godot/).
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

RAIZ = os.path.join(os.path.dirname(__file__), "..", "godot")
SALIDA = os.path.join(RAIZ, "arte", "pintado")
os.makedirs(SALIDA, exist_ok=True)
F = 4   # cuántas veces más grande que el pixel art

LUZ = np.array([-0.55, -0.62, 0.56])
LUZ = LUZ / np.linalg.norm(LUZ)


def hx(c):
    c = c.lstrip("#")
    return np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], dtype=float)


def rampa(paleta, t):
    """color en una rampa de colores (t de 0 a 1)"""
    t = min(max(t, 0.0), 0.9999) * (len(paleta) - 1)
    i = int(t)
    f = t - i
    return paleta[i] * (1 - f) + paleta[i + 1] * f


# verdes del follaje: sombra verde azulada -> verde -> verde amarillo -> brillo cálido
VERDE = [hx(c) for c in ["#173a35", "#22563a", "#2f7a3a", "#4f9e3c", "#86c24a", "#c8e070", "#f4f0a0"]]
VERDE_B = [hx(c) for c in ["#143430", "#1e4c3a", "#2a6c40", "#428a44", "#6fae4e", "#a8d06a", "#e2eca0"]]   # más frío
VERDE_A = [hx(c) for c in ["#1c3c2c", "#2e5e30", "#467e2e", "#6e9e34", "#a4c248", "#dade70", "#fff2a8"]]   # más amarillo
PINO = [hx(c) for c in ["#0f2c2c", "#173f36", "#225a3e", "#2f7644", "#4c9450", "#86ba66", "#c6dc90"]]
ROSA = [hx(c) for c in ["#5a2a48", "#8a3a64", "#c0588a", "#e07aa8", "#f4a4c4", "#ffd0e0", "#fff0f4"]]
TRONCO = [hx(c) for c in ["#2a1a16", "#4a2e22", "#6a4430", "#8a5e40", "#b08058"]]


def pincelada(d, x, y, largo, ancho, ang, col, alfa=255):
    """una hoja / pincelada: elipse alargada girada"""
    pts = []
    for k in range(10):
        a = k / 10 * math.tau
        px, py = math.cos(a) * largo / 2, math.sin(a) * ancho / 2
        pts.append((x + px * math.cos(ang) - py * math.sin(ang), y + px * math.sin(ang) + py * math.cos(ang)))
    d.polygon(pts, fill=(int(col[0]), int(col[1]), int(col[2]), alfa))


class Lienzo:
    def __init__(self, w, h, semilla):
        self.w, self.h = w, h
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im, "RGBA")
        self.r = random.Random(semilla)

    def guardar(self, nombre, suave=0.6):
        im = self.im
        if suave:
            # ablanda apenas los bordes de cada pincelada (pintura, no recorte)
            a = im.getchannel("A").filter(ImageFilter.GaussianBlur(suave))
            im = im.filter(ImageFilter.GaussianBlur(suave * 0.5))
            im.putalpha(a)
        # píxeles casi transparentes: color del vecino (sin bordes oscuros al filtrar en el juego)
        arr = np.array(im).astype(float)
        al = arr[..., 3:4] / 255.0
        col = arr[..., :3]
        pre = Image.fromarray(np.clip(np.concatenate([col * al, al * 255], 2), 0, 255).astype(np.uint8))
        bl = np.array(pre.filter(ImageFilter.GaussianBlur(6))).astype(float)
        bl_a = np.maximum(bl[..., 3:4], 1.0) / 255.0
        relleno = bl[..., :3] / bl_a
        mezcla = np.where(al > 0.5, col, col * al * 2 + relleno * (1 - np.minimum(al * 2, 1)))
        out = np.concatenate([mezcla, arr[..., 3:4]], 2)
        Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(os.path.join(SALIDA, nombre + ".png"))
        print("listo", nombre, self.w, self.h)


def copa(lz, grupos, paleta, n_hojas, hoja=(9, 5), ang_base=None, variar=0.08, aire=1.0):
    """follaje: grupos = [(cx, cy, r)], cada uno como una esfera con luz. Se pintan de atrás (arriba)
    hacia adelante (abajo), cada grupo entero con miles de hojas de lo oscuro a lo claro: así cada mata
    de hojas se lee por separado, con su lado iluminado y su sombra."""
    r = lz.r
    y_min = min(g[1] - g[2] for g in grupos)
    y_max = max(g[1] + g[2] for g in grupos)
    area = sum(g[2] ** 2 for g in grupos)
    for g in sorted(grupos, key=lambda g: g[1]):
        cx, cy, rad = g
        n = int(n_hojas * rad * rad / area) + 20
        hojas = []
        for _ in range(n):
            a = r.random() * math.tau
            rr = math.sqrt(r.random()) * rad * (1.0 + 0.1 * aire)
            x, y = cx + math.cos(a) * rr, cy + math.sin(a) * rr * 0.9
            nx, ny = (x - cx) / rad, (y - cy) / rad
            nz = math.sqrt(max(0.0, 1 - nx * nx - ny * ny))
            luz = max(0.0, nx * LUZ[0] + ny * LUZ[1] + nz * LUZ[2])
            baja = (y - y_min) / max(1.0, y_max - y_min)   # abajo del árbol: más sombra
            t = 0.02 + 0.82 * luz ** 1.25 - 0.2 * baja + r.uniform(-variar, variar) * 2
            hojas.append((t, x, y, math.hypot(nx, ny)))
        hojas.sort(key=lambda h: h[0])
        for t, x, y, borde in hojas:
            col = rampa(paleta, t) * r.uniform(0.95, 1.04)
            L, A = hoja
            s = r.uniform(0.7, 1.3) * (1.2 if borde > 0.85 else 1.0)
            ang = (ang_base if ang_base is not None else r.uniform(0, math.pi)) + r.uniform(-0.5, 0.5)
            pincelada(lz.d, x, y, L * s, A * s, ang, col, 240)
        # toques de luz sueltos arriba a la izquierda de cada mata
        for _ in range(max(3, n // 40)):
            a = r.uniform(math.pi * 1.05, math.pi * 1.55)
            rr = rad * r.uniform(0.3, 0.75)
            pincelada(lz.d, cx + math.cos(a) * rr, cy + math.sin(a) * rr, hoja[0] * 0.85, hoja[1] * 0.75, r.uniform(0, math.pi), rampa(paleta, r.uniform(0.86, 0.98)), 230)


def tronco(lz, x0, y_suelo, y_top, ancho, ramas=True):
    r = lz.r
    d = lz.d
    for i in range(int(y_suelo - y_top)):
        y = y_suelo - i
        k = i / max(1.0, y_suelo - y_top)
        w = ancho * (1.0 - 0.35 * k) + (6 if i < 8 else 0) * (1 - i / 8)
        for j in range(int(w)):
            u = j / max(1.0, w - 1)
            # luz desde la izquierda
            t = 0.75 - u * 0.6 + r.uniform(-0.08, 0.08)
            col = rampa(TRONCO, t)
            d.point((x0 - w / 2 + j, y), fill=(int(col[0]), int(col[1]), int(col[2]), 255))
    # vetas
    for _ in range(int((y_suelo - y_top) / 4)):
        y = r.uniform(y_top, y_suelo)
        x = x0 + r.uniform(-ancho * 0.35, ancho * 0.35)
        pincelada(d, x, y, r.uniform(8, 18), 2.2, math.pi / 2 + r.uniform(-0.2, 0.2), rampa(TRONCO, r.uniform(0.0, 0.3)), 200)
    if ramas:
        for s in (-1, 1):
            for k in range(14):
                y = y_top + 30 - k * 3
                pincelada(d, x0 + s * (6 + k * 2.2), y, 10, 5, s * 0.8, rampa(TRONCO, 0.45), 255)


def arbol(nombre, w0, h0, ax, ay, paleta, semilla, flores=None):
    """árbol de hojas: copa redonda de varios grupos + tronco"""
    W, H = w0 * F, h0 * F
    lz = Lienzo(W, H, semilla)
    r = lz.r
    cx = ax * F
    suelo = ay * F
    alto_tronco = H * 0.34
    tronco(lz, cx, suelo, suelo - alto_tronco - 40, W * 0.13)
    top = H * 0.06
    base = suelo - alto_tronco + 10
    rc = (base - top) * 0.34
    ccx, ccy = cx, (top + base) / 2
    grupos = [(ccx, ccy, rc)]
    for k in range(7):
        a = math.pi * (0.9 + 1.2 * k / 6)   # de la izquierda, por arriba, a la derecha
        grupos.append((ccx + math.cos(a) * rc * 0.7 + r.uniform(-8, 8), ccy + math.sin(a) * rc * 0.62 + r.uniform(-6, 6), rc * r.uniform(0.5, 0.66)))
    grupos.append((ccx - rc * 0.52, ccy + rc * 0.42, rc * 0.5))
    grupos.append((ccx + rc * 0.52, ccy + rc * 0.42, rc * 0.5))
    grupos.append((ccx + r.uniform(-6, 6), ccy + rc * 0.55, rc * 0.52))
    grupos.sort(key=lambda g: g[1])
    copa(lz, grupos, paleta, int(W * H / 20), hoja=(14, 7.5))
    if flores:
        for _ in range(int(W * H / 600)):
            g = grupos[r.randrange(len(grupos))]
            a = r.random() * math.tau
            rr = math.sqrt(r.random()) * g[2] * 0.95
            lz.d.ellipse((g[0] + math.cos(a) * rr - 3, g[1] + math.sin(a) * rr - 3, g[0] + math.cos(a) * rr + 3, g[1] + math.sin(a) * rr + 3), fill=tuple(int(c) for c in hx(r.choice(flores))) + (255,))
    lz.guardar(nombre)


def pino(nombre, w0, h0, ax, ay, semilla):
    """conífera: pisos de ramas que caen, de arriba (atrás) a abajo (adelante); cada piso con el borde de
    abajo ondulado (puntas de ramas), su parte de arriba en la sombra del piso anterior, y punta fina"""
    W, H = w0 * F, h0 * F
    lz = Lienzo(W, H, semilla)
    r = lz.r
    cx = ax * F
    suelo = ay * F
    tronco(lz, cx, suelo, suelo - 70, W * 0.1, ramas=False)
    pisos = 6
    top = H * 0.02
    base = suelo - 36
    alto = base - top
    for p in range(pisos - 1, -1, -1):   # de arriba hacia abajo: el de abajo tapa al de arriba
        k = p / (pisos - 1)               # 0 abajo, 1 arriba
        y_b = base - alto * k * 0.82
        y_t = y_b - alto * (0.34 if p < pisos - 1 else 0.3)
        if p == pisos - 1:
            y_t = top
        ancho = W * (0.47 - 0.34 * k)
        n = int(ancho * (y_b - y_t) * 0.75)
        hojas = []
        ondas = r.randint(4, 6)
        fase = r.uniform(0, math.tau)
        for _ in range(n):
            v = r.random() ** 0.75          # 0 arriba del piso, 1 abajo
            half = ancho * (0.08 + 0.92 * v)
            x = cx + r.uniform(-half, half)
            u = (x - cx) / max(1.0, ancho)
            ola = 0.5 + 0.5 * math.cos(u * ondas * math.pi + fase)   # puntas de ramas que cuelgan
            y = y_t + (y_b - y_t) * v + ola * 14 * v
            # arriba del piso: sombra del piso de encima; al medio: la cara iluminada; abajo: las puntas
            # que cuelgan, más oscuras. Más luz a la izquierda.
            perfil = 0.55 * math.sin(min(1.0, v / 0.85) * math.pi) ** 0.7 - 0.25 * max(0.0, v - 0.8) * 5
            if p == pisos - 1:
                perfil = 0.45 + 0.1 * v
            t = 0.12 + perfil - u * 0.42 + r.uniform(-0.09, 0.09) + k * 0.06
            hojas.append((t, x, y))
        hojas.sort(key=lambda h: h[0])
        for t, x, y in hojas:
            s = 1 if x < cx else -1
            pincelada(lz.d, x, y, r.uniform(10, 18), r.uniform(3.5, 5.5), math.pi / 2 - s * r.uniform(0.4, 1.0), rampa(PINO, t) * r.uniform(0.95, 1.05), 240)
    lz.guardar(nombre)


def arbusto(nombre, w0, h0, ax, ay, paleta, semilla, flores=None, grupos_n=5):
    W, H = w0 * F, h0 * F
    lz = Lienzo(W, H, semilla)
    r = lz.r
    cx, suelo = ax * F, ay * F
    rc = min(W * 0.3, (suelo - H * 0.1) * 0.5)
    grupos = []
    for k in range(grupos_n):
        u = (k / max(1, grupos_n - 1) - 0.5)
        grupos.append((cx + u * W * 0.52, suelo - rc * r.uniform(0.75, 1.05) - (1 - abs(u) * 2) * rc * 0.35, rc * r.uniform(0.62, 0.82)))
    grupos.sort(key=lambda g: g[1])
    lz.d.ellipse((cx - W * 0.42, suelo - 14, cx + W * 0.42, suelo + 6), fill=(20, 40, 30, 110))
    copa(lz, grupos, paleta, int(W * H / 22), hoja=(12, 6))
    if flores:
        for _ in range(int(W * H / 260)):
            g = grupos[r.randrange(len(grupos))]
            a = r.uniform(math.pi, math.tau)
            rr = math.sqrt(r.random()) * g[2]
            x, y = g[0] + math.cos(a) * rr, g[1] + math.sin(a) * rr * 0.9
            c = hx(r.choice(flores))
            lz.d.ellipse((x - 4, y - 4, x + 4, y + 4), fill=tuple(int(v) for v in c) + (255,))
            lz.d.ellipse((x - 1.5, y - 1.5, x + 1.5, y + 1.5), fill=(255, 240, 160, 255))
    lz.guardar(nombre)


def hierba(nombre, w, h, semilla, n, alto=(0.55, 1.0), paleta=VERDE_A, flores=None, tope=0.9):
    """mata de pasto: hojas finas y curvas, oscuras abajo y claras en la punta"""
    lz = Lienzo(w, h, semilla)
    r = lz.r
    d = lz.d
    hojas = []
    for _ in range(n):
        x = w * r.uniform(0.08, 0.92)
        hojas.append((r.random(), x))
    hojas.sort()
    for prof, x in hojas:
        largo = h * r.uniform(*alto) * (0.75 + 0.25 * (1 - abs(x / w - 0.5) * 2))
        curva = r.uniform(-0.5, 0.5) + (x / w - 0.5) * 0.9
        ancho = r.uniform(2.2, 3.6) * w / 64
        pasos = 14
        px, py = x, h - 1
        for i in range(pasos):
            k = i / pasos
            nx = x + curva * largo * 0.45 * k * k
            ny = h - 1 - largo * k
            col = rampa(paleta, 0.15 + (tope - 0.15) * k * (0.7 + 0.3 * prof) + r.uniform(-0.04, 0.04))
            wk = ancho * (1 - k * 0.85)
            d.line((px, py, nx, ny), fill=(int(col[0]), int(col[1]), int(col[2]), 255), width=max(1, int(round(wk))))
            px, py = nx, ny
    if flores:
        for _ in range(len(flores) * 2):
            x, y = w * r.uniform(0.15, 0.85), h * r.uniform(0.15, 0.55)
            c = hx(r.choice(flores))
            rr = w / 40
            for k in range(5):
                a = k / 5 * math.tau
                d.ellipse((x + math.cos(a) * rr - rr, y + math.sin(a) * rr - rr, x + math.cos(a) * rr + rr, y + math.sin(a) * rr + rr), fill=tuple(int(v) for v in c) + (255,))
            d.ellipse((x - rr * 0.8, y - rr * 0.8, x + rr * 0.8, y + rr * 0.8), fill=(255, 220, 110, 255))
    lz.guardar(nombre, suave=0.4)


# ---------------------------------------------------------------- texturas del suelo (se repiten)
def _ruido(n, escala, semilla):
    rng = np.random.default_rng(semilla)
    g = rng.random((n // escala + 1, n // escala + 1))
    g[-1, :] = g[0, :]
    g[:, -1] = g[:, 0]
    im = Image.fromarray((g * 255).astype(np.uint8)).resize((n + escala, n + escala), Image.BICUBIC).crop((0, 0, n, n))
    return np.array(im).astype(float) / 255.0


def detalle(nombre, n, paleta, semilla, trazos, largo, ancho, vertical=False, piedras=0):
    """textura de detalle en gris alrededor de 128 (el juego la multiplica por el color del suelo)"""
    r = random.Random(semilla)
    base = 0.5 + (_ruido(n, 64, semilla) - 0.5) * 0.35 + (_ruido(n, 16, semilla + 1) - 0.5) * 0.2
    im = Image.fromarray(np.stack([base * 255] * 3 + [np.full((n, n), 255.0)], 2).astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(im, "RGBA")
    for _ in range(trazos):
        x, y = r.uniform(0, n), r.uniform(0, n)
        v = r.uniform(0.3, 0.8)
        ang = (-math.pi / 2 + r.uniform(-0.6, 0.6)) if vertical else r.uniform(0, math.pi)
        L = largo * r.uniform(0.6, 1.4)
        col = (int(255 * v),) * 3
        for ox in (-n, 0, n):        # repetida sin costura
            for oy in (-n, 0, n):
                pincelada(d, x + ox, y + oy, L, ancho * r.uniform(0.7, 1.3), ang, col, 70)
    for _ in range(piedras):
        x, y = r.uniform(0, n), r.uniform(0, n)
        rr = r.uniform(2, 5)
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                d.ellipse((x + ox - rr, y + oy - rr * 0.7, x + ox + rr, y + oy + rr * 0.7), fill=(70, 70, 70, 140))
                d.ellipse((x + ox - rr * 0.8, y + oy - rr * 0.8, x + ox + rr * 0.5, y + oy), fill=(215, 215, 215, 150))
    im = im.filter(ImageFilter.GaussianBlur(0.7)).convert("RGB")
    im.save(os.path.join(SALIDA, nombre + ".png"))
    print("listo", nombre)


if __name__ == "__main__":
    # tamaños y anclas iguales a arte/props.json
    arbol("arbol1", 84, 120, 42, 112, VERDE, 11)
    arbol("arbol2", 90, 130, 45, 122, VERDE_A, 12)
    arbol("arbol3", 84, 120, 42, 112, VERDE_B, 13)
    arbol("arbol_flor", 90, 130, 45, 122, ROSA, 14, flores=["#ffffff", "#ffe0ec"])
    pino("pino1", 64, 112, 32, 104, 21)
    pino("pino2", 76, 128, 38, 120, 22)
    arbusto("arbusto", 52, 40, 26, 38, VERDE, 31)
    arbusto("flores", 52, 40, 26, 38, VERDE_A, 32, flores=["#f06aa0", "#ffffff", "#ffd050", "#a070e0", "#ff8a5a"], grupos_n=4)
    hierba("hierba_alta", 128, 96, 41, 70, alto=(0.6, 1.0), paleta=VERDE, tope=0.7)
    hierba("mata", 64, 48, 42, 22, alto=(0.35, 0.8))
    hierba("mata_flor", 64, 48, 43, 16, alto=(0.35, 0.7), flores=["#ffffff", "#f07aa8", "#ffd850"])
    detalle("det_pasto", 512, None, 51, 5200, 16, 4.5, vertical=True)
    detalle("det_tierra", 512, None, 52, 1800, 12, 5, piedras=120)
