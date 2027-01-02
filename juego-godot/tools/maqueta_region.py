#!/usr/bin/env python3
"""Prepara la maqueta 3D del mapa de la región (como js/regionmap3d.js, pero con más detalle).

Salidas (en godot/arte/menu/):
  maqueta_alto_1.png / _2.png   altura del terreno, 321x241 (un punto por píxel del mapa de 320x240),
                                codificada en 16 bits: rojo = parte alta, verde = parte baja.
                                0 = -1,0 ; 65535 = +4,0 (en unidades del mundo: 1 unidad = 10 píxeles).
  maqueta_color_1.png / _2.png  el terreno pintado en pixel art, 3 puntos por píxel del mapa (960x720).
y godot/datos/maqueta.json: árboles (posición y tipo) para ponerlos en 3D.

_1 es antes de terminar el capítulo 1 (el sur del volcán sigue llano y tapado de niebla), _2 después.

Uso: python3 tools/maqueta_region.py
"""
import json
import os

import numpy as np
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
GODOT = os.path.join(AQUI, "..", "godot")
MW, MH = 320, 240   # el mapa del juego
H_MIN, H_MAX = -1.0, 4.0


def hexc(s):
    s = s.lstrip("#")
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], dtype=float)


class Ruido:
    """ruido de valor suave (0..1) que se puede pedir en cualquier punto"""

    def __init__(self, semilla, n=256):
        r = np.random.default_rng(semilla)
        self.g = r.random((n, n))
        self.n = n

    def __call__(self, x, y):
        n = self.n
        x0 = np.floor(x).astype(int)
        y0 = np.floor(y).astype(int)
        fx, fy = x - x0, y - y0
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        g = self.g
        a = g[y0 % n, x0 % n] * (1 - fx) + g[y0 % n, (x0 + 1) % n] * fx
        b = g[(y0 + 1) % n, x0 % n] * (1 - fx) + g[(y0 + 1) % n, (x0 + 1) % n] * fx
        return a * (1 - fy) + b * fy

    def fbm(self, x, y, oct=3):
        out, amp, tot, f = 0.0, 1.0, 0.0, 1.0
        for _ in range(oct):
            out = out + self(x * f + 17 * f, y * f + 31 * f) * amp
            tot += amp
            amp *= 0.5
            f *= 2.0
        return out / tot


def dist_poligono(poly, xs, ys):
    """distancia con signo al borde del polígono (positiva adentro)"""
    d = np.full(xs.shape, 1e9)
    dentro = np.zeros(xs.shape, dtype=bool)
    n = len(poly)
    for i in range(n):
        ax, ay = poly[i]
        bx, by = poly[(i + 1) % n]
        vx, vy = bx - ax, by - ay
        t = np.clip(((xs - ax) * vx + (ys - ay) * vy) / (vx * vx + vy * vy), 0, 1)
        d = np.minimum(d, np.hypot(xs - (ax + t * vx), ys - (ay + t * vy)))
        cruza = ((ay > ys) != (by > ys)) & (xs < (bx - ax) * (ys - ay) / (by - ay + 1e-9) + ax)
        dentro ^= cruza
    return np.where(dentro, d, -d)


R = json.load(open(os.path.join(GODOT, "datos/js/region.json")))
GEO = R["geo"]
N1, N2, N3, N4, N5 = Ruido(1), Ruido(2), Ruido(3), Ruido(4), Ruido(5)


def campo(xs, ys, ch2):
    """altura (unidades), distancia a la costa (px) y pesos de cada bioma, en los puntos (xs, ys) del mapa"""
    sd = dist_poligono(GEO["LAND"], xs, ys) + (N1.fbm(xs / 30, ys / 30, 4) - 0.5) * 46 + (N2(xs / 6, ys / 6) - 0.5) * 6
    h = 0.14 + N3.fbm(xs / 14, ys / 14) * 0.14 + np.clip(sd / 8.0, 0, 1) * 0.06
    pesos = {"forest": 0, "mount": 0, "volcano": 0, "lake": 0, "dusk": 0, "crater": 0}
    pesos = {k: np.zeros(xs.shape) for k in pesos}
    for B in GEO["BIOMES"]:
        if B["k"] == "volcano" and not ch2 and B["y"] > 160:
            continue
        w = 1 - (np.hypot(xs - B["x"], ys - B["y"]) / B["r"] + (N4(xs / 8 + B["x"], ys / 8) - 0.5) * 0.5)
        w = np.clip(w, 0, None)
        k = B["k"]
        if k == "mount":
            cresta = 1 - np.abs(N5.fbm(xs / 6, ys / 6, 3) * 2 - 1)   # crestas afiladas
            h = h + np.power(w, 1.4) * (1.6 + B["r"] / 30) + N4(xs / 4, ys / 4) * w * 0.4 + cresta * np.power(w, 0.8) * 0.45
        elif k == "volcano":
            borde = w > 0.85
            h = h + np.where(borde, 2.3 - (w - 0.85) * 6, np.power(w, 1.2) * 2.7)
            pesos["crater"] = np.maximum(pesos["crater"], np.clip((w - 0.8) / 0.2, 0, 1))
        elif k == "forest":
            h = h + w * 0.18
        elif k == "lake":
            h = h - w * 1.0
        elif k == "dusk":
            h = h + w * 0.1
        pesos[k] = np.maximum(pesos[k], w)
    mar = sd <= 0
    h = np.where(mar, -0.32 - np.clip(-sd / 30, 0, 1) * 0.5 + (N3(xs / 9, ys / 9) - 0.5) * 0.08, h)
    return h, sd, pesos


def alto_png(ch2):
    ys, xs = np.mgrid[0:MH + 1, 0:MW + 1].astype(float)
    h, _, _ = campo(xs, ys, ch2)
    v = np.clip((h - H_MIN) / (H_MAX - H_MIN), 0, 1) * 65535
    v = v.astype(np.uint32)
    img = np.zeros((MH + 1, MW + 1, 3), dtype=np.uint8)
    img[..., 0] = v >> 8
    img[..., 1] = v & 255
    Image.fromarray(img).save(os.path.join(GODOT, "arte/menu/maqueta_alto_%d.png" % (2 if ch2 else 1)))


def color_png(ch2, K=3):
    W, H = MW * K, MH * K
    ys, xs = np.mgrid[0:H, 0:W].astype(float)
    xs, ys = (xs + 0.5) / K, (ys + 0.5) / K
    h, sd, pw = campo(xs, ys, ch2)
    # pendiente y luz (sol arriba a la izquierda, como en el juego)
    gy, gx = np.gradient(h, 1.0 / K)
    gx, gy = gx * 10, gy * 10     # 1 unidad = 10 px
    n = np.stack([-gx, np.ones_like(h), -gy], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    luz = np.array([-0.5, 0.75, -0.45])
    luz /= np.linalg.norm(luz)
    lam = np.clip((n * luz).sum(-1), 0, 1)
    pend = 1 - n[..., 1]
    dither = ((np.floor(xs * K) + np.floor(ys * K)) % 2).astype(float)
    rng = np.random.default_rng(9)
    img = np.zeros((H, W, 3))

    # ---- fondo del mar (se ve a través del agua): arena clara en la orilla, azul hondo lejos
    prof = np.clip(-h / 0.8, 0, 1)
    img[:] = hexc("#e0d8a8") * (1 - prof[..., None]) ** 2 + hexc("#1c3c78") * (1 - (1 - prof[..., None]) ** 2)

    tierra = h > -0.02
    # ---- pasto: tres verdes con bordes tramados
    g = N2.fbm(xs / 7, ys / 7)
    g2 = N5(xs / 3, ys / 3)
    verde = np.where(g[..., None] > 0.58, hexc("#86c060"), np.where(g[..., None] < 0.42, hexc("#558e42"), hexc("#6eaa52")))
    t1 = (np.abs(g - 0.58) < 0.025) & (dither > 0)
    verde[t1] = hexc("#7ab45a")
    t2 = (np.abs(g - 0.42) < 0.025) & (dither > 0)
    verde[t2] = hexc("#609c4a")
    verde = verde + ((g2 - 0.5) * 18)[..., None]
    img[tierra] = verde[tierra]
    # florcitas y pastitos
    fl = tierra & (rng.random((H, W)) < 0.006) & (sd > 5)
    img[fl] = hexc("#f4f0c0")
    fl2 = tierra & (rng.random((H, W)) < 0.004) & (sd > 5)
    img[fl2] = hexc("#f08ab0")
    pt = tierra & (rng.random((H, W)) < 0.03)
    img[pt] = img[pt] * 0.85

    # ---- playa
    playa = tierra & (sd < 3.0) & (h < 0.32)
    img[playa] = np.where((sd[playa] < 1.2)[..., None], hexc("#cdb878"), hexc("#ecdca0"))
    orilla = (h > -0.06) & (h <= -0.02)
    img[orilla] = hexc("#f4ecc8")

    def mezcla(mask, col, a):
        a = np.clip(a, 0, 1)
        if np.ndim(a):
            a = a[mask][..., None]
        img[mask] = img[mask] * (1 - a) + (hexc(col) if isinstance(col, str) else col[mask]) * a

    # ---- bosque: suelo oscuro con matas (los árboles se ponen en 3D encima)
    f = pw["forest"]
    m = tierra & (f > 0.02)
    mezcla(m, "#3c7432", np.clip(f * 2.2, 0, 0.9) * (0.75 + 0.25 * dither))
    mat = m & (N3(xs * 1.3, ys * 1.3) > 0.62)
    mezcla(mat, "#2a5a28", np.clip(f * 2, 0, 0.8))

    # ---- ocaso (pantano violeta)
    d = pw["dusk"]
    m = tierra & (d > 0.02)
    mezcla(m, "#6e5a9c", np.clip(d * 1.8, 0, 0.7))
    charco = m & (N4(xs / 2.5, ys / 2.5) > 0.7) & (d > 0.3)
    img[charco] = hexc("#4a3c78")

    # ---- montañas: del pasto a la roca y a la nieve, según altura y pendiente
    roca_c = np.where((lam > 0.62)[..., None], hexc("#b4a68a"), np.where((lam > 0.4)[..., None], hexc("#8e806a"), hexc("#665a4c")))
    estr = (np.sin(h * 26 + N2(xs / 5, ys / 5) * 4) > 0.75) & (h > 0.7)
    roca_c[estr] = roca_c[estr] * 0.82
    a_roca = np.clip((h - 0.5) / 0.35, 0, 1) * np.clip(0.4 + pend * 3, 0, 1)
    a_roca = np.where(dither > 0, np.clip(a_roca * 1.15, 0, 1), a_roca * 0.9)
    m = tierra & (a_roca > 0.02)
    mezcla(m, roca_c, a_roca)
    # pinos de altura como puntitos
    nieve_lim = 2.05 + (N3(xs / 4, ys / 4) - 0.5) * 0.4
    nieve = tierra & (h > nieve_lim) & (pw["volcano"] < 0.05)
    nieve_c = np.where((lam > 0.5)[..., None], hexc("#f6f8ff"), hexc("#c4cce4"))
    img[nieve] = nieve_c[nieve]
    borde_n = tierra & (np.abs(h - nieve_lim) < 0.06) & (dither > 0) & (pw["volcano"] < 0.05)
    img[borde_n] = hexc("#dde2f0")

    # ---- volcán: basalto, lava en el cráter y ríos de lava que bajan
    v = pw["volcano"]
    m = tierra & (v > 0.02)
    bas = np.where((lam > 0.55)[..., None], hexc("#6a4c46"), np.where((lam > 0.35)[..., None], hexc("#4a3434"), hexc("#2e2024")))
    mezcla(m, bas, np.clip(v * 2.5, 0, 0.95))
    cr = pw["crater"]
    lava = tierra & (cr > 0.35)
    img[lava] = np.where((N2(xs * 2, ys * 2) > 0.5)[..., None], hexc("#ff9a30"), hexc("#ffd060"))[lava]
    rio = tierra & (v > 0.25) & (v < 0.85) & (np.abs(np.sin(np.arctan2(ys - 176, xs - 238) * 3 + N4(xs / 6, ys / 6) * 2.2)) < 0.07)
    img[rio] = hexc("#e85a20")
    rio2 = tierra & (v > 0.25) & (v < 0.85) & (np.abs(np.sin(np.arctan2(ys - 176, xs - 238) * 3 + N4(xs / 6, ys / 6) * 2.2)) < 0.15) & ~rio
    img[rio2] = img[rio2] * 0.6 + hexc("#8a2a14") * 0.4

    # ---- lago: arena en la orilla (el agua la pone el juego)
    # ---- acantilados: donde la pendiente es fuerte, más oscuro
    cl = tierra & (pend > 0.35) & (h < 1.4)
    img[cl] = img[cl] * 0.8

    # ---- sombreado suave horneado (la luz del juego hace el resto)
    somb = 0.82 + 0.3 * lam
    img = img * np.where(tierra, somb, 1.0)[..., None]
    out = np.clip(img, 0, 255).astype(np.uint8)
    Image.fromarray(out).save(os.path.join(GODOT, "arte/menu/maqueta_color_%d.png" % (2 if ch2 else 1)))


def arboles():
    """posiciones de árboles (px del mapa): bosques tupidos, pinos en las faldas, secos en el ocaso"""
    rng = np.random.default_rng(11)
    out = []
    ys, xs = np.mgrid[0:MH, 0:MW].astype(float)
    h, sd, pw = campo(xs, ys, True)
    tomados = []
    for _ in range(60000):
        x, y = rng.random() * MW, rng.random() * MH
        ix, iy = int(x), int(y)
        if h[iy, ix] < 0.12 or sd[iy, ix] < 2.5:
            continue
        f, d, mo, vo = pw["forest"][iy, ix], pw["dusk"][iy, ix], pw["mount"][iy, ix], pw["volcano"][iy, ix]
        if vo > 0.05:
            continue
        if any(abs(x - q[0]) < 2.2 and abs(y - q[1]) < 1.8 for q in tomados[-400:]):
            continue
        if f > 0.08 and rng.random() < f * 1.6:
            out.append([round(x, 1), round(y, 1), "arbol" if rng.random() < 0.6 else "pino"])
        elif d > 0.1 and rng.random() < d * 0.25:
            out.append([round(x, 1), round(y, 1), "seco"])
        elif mo > 0.05 and h[iy, ix] < 1.2 and rng.random() < 0.12:
            out.append([round(x, 1), round(y, 1), "pino"])
        elif f < 0.01 and d < 0.01 and mo < 0.01 and rng.random() < 0.0025:
            out.append([round(x, 1), round(y, 1), "arbol"])
        if out and out[-1][0] == round(x, 1) and out[-1][1] == round(y, 1):
            tomados.append((x, y))
    # no encima de los lugares ni de los caminos
    nodos = R["nodes"]

    def lejos(p):
        for nd in nodos.values():
            if np.hypot(p[0] - nd["x"], p[1] - nd["y"]) < 9:
                return False
        for a, b in R["links"]:
            if a not in nodos or b not in nodos:
                continue
            A, B = nodos[a], nodos[b]
            vx, vy = B["x"] - A["x"], B["y"] - A["y"]
            t = max(0, min(1, ((p[0] - A["x"]) * vx + (p[1] - A["y"]) * vy) / (vx * vx + vy * vy + 1e-9)))
            if np.hypot(p[0] - (A["x"] + t * vx), p[1] - (A["y"] + t * vy)) < 3.2:
                return False
        return True

    out = [p for p in out if lejos(p)]
    json.dump({"arboles": out}, open(os.path.join(GODOT, "datos/maqueta.json"), "w"), separators=(",", ":"))
    return len(out)


if __name__ == "__main__":
    for ch2 in (False, True):
        alto_png(ch2)
        color_png(ch2)
    print("árboles:", arboles())
    print("listo")
