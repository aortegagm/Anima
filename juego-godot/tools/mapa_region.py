#!/usr/bin/env python3
"""Dibuja el mapa ilustrado de la región (pixel art) a partir de godot/datos/js/region.json.

Salida: godot/arte/menu/mapa_region.png, de 426x240 (un pixel = un punto de la pantalla del juego;
el menú lo agranda sin suavizar). Los caminos, pueblos y la niebla del capítulo 2 los dibuja el
juego encima (cambian según lo que hayas visitado).

Uso: python3 tools/mapa_region.py
"""
import json
import os

import numpy as np
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
GODOT = os.path.join(AQUI, "..", "godot")
W, H, OX = 426, 240, 53          # el mapa del juego va corrido 53 puntos a la derecha
rng = np.random.default_rng(7)


def hexc(s):
    s = s.lstrip("#")
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], dtype=float)


def ruido(escala, semilla, octavas=3):
    """ruido de valor suave, de 0 a 1"""
    r = np.random.default_rng(semilla)
    out = np.zeros((H, W))
    amp, tot = 1.0, 0.0
    for o in range(octavas):
        s = escala / (2 ** o)
        gw, gh = int(W / s) + 3, int(H / s) + 3
        g = r.random((gh, gw))
        ys, xs = np.mgrid[0:H, 0:W] / s
        x0, y0 = xs.astype(int), ys.astype(int)
        fx, fy = xs - x0, ys - y0
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        a = g[y0, x0] * (1 - fx) + g[y0, x0 + 1] * fx
        b = g[y0 + 1, x0] * (1 - fx) + g[y0 + 1, x0 + 1] * fx
        out += (a * (1 - fy) + b * fy) * amp
        tot += amp
        amp *= 0.5
    return out / tot


def dist_poligono(poly):
    """distancia con signo al borde del polígono (positiva adentro)"""
    ys, xs = np.mgrid[0:H, 0:W].astype(float)
    d = np.full((H, W), 1e9)
    dentro = np.zeros((H, W), dtype=bool)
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


def main():
    R = json.load(open(os.path.join(GODOT, "datos/js/region.json")))
    geo = R["geo"]
    land = [(x + OX, y) for x, y in geo["LAND"]]
    img = np.zeros((H, W, 3))
    ys, xs = np.mgrid[0:H, 0:W]
    dither = ((xs + ys) % 2).astype(float)

    # ---- costa irregular
    n1 = ruido(34, 1)
    n2 = ruido(8, 2, 2)
    sd = dist_poligono(land) + (n1 - 0.5) * 34 + (n2 - 0.5) * 6
    tierra = sd > 0

    # ---- mar: más claro cerca de la costa, con vetas
    prof = np.clip(-sd / 26.0, 0, 1)
    mar_c = hexc("#6aa4d8") * (1 - prof[..., None]) + hexc("#2a5494") * prof[..., None]
    vet = ruido(10, 3, 2)
    mar_c += ((vet > 0.62) * 10)[..., None]
    mar_c -= ((vet < 0.3) * 8)[..., None]
    img[:] = mar_c
    espuma = (~tierra) & (sd > -1.6)
    img[espuma] = hexc("#d8eef8")
    bajo = (~tierra) & (sd <= -1.6) & (sd > -4.5) & (dither > 0)
    img[bajo] = img[bajo] * 0.7 + hexc("#9ad0ec") * 0.3

    # ---- tierra: arena en la orilla, pasto con manchas
    g = ruido(14, 4)
    pasto = np.where(g[..., None] > 0.58, hexc("#8ccc66"), np.where(g[..., None] < 0.4, hexc("#62a24a"), hexc("#76b858")))
    borde = (g > 0.54) & (g < 0.58) & (dither > 0)
    pasto[borde] = hexc("#8ccc66")
    borde2 = (g > 0.4) & (g < 0.44) & (dither > 0)
    pasto[borde2] = hexc("#62a24a")
    img[tierra] = pasto[tierra]
    arena = tierra & (sd < 3.2)
    img[arena] = np.where((sd[arena] < 1.4)[..., None], hexc("#c8b070"), hexc("#e6d496"))
    # pastitos sueltos
    flores = tierra & (sd > 4) & (rng.random((H, W)) < 0.015)
    img[flores] = hexc("#a8e080")

    def circulo(cx, cy, r, ruidoso=0.0, semilla=0):
        d = np.hypot(xs - cx, ys - cy)
        if ruidoso:
            d = d + (ruido(5, semilla, 2) - 0.5) * ruidoso
        return (d < r) & tierra

    def pinta(mask, col, mezcla=1.0):
        img[mask] = img[mask] * (1 - mezcla) + hexc(col) * mezcla

    biomas = geo["BIOMES"]
    # suelos de cada zona
    for i, b in enumerate(biomas):
        cx, cy, r = b["x"] + OX, b["y"], b["r"]
        if b["k"] == "forest":
            pinta(circulo(cx, cy, r * 0.95, 8, 10 + i), "#4e8c3c", 0.8)
        elif b["k"] == "mount":
            pinta(circulo(cx, cy, r * 0.9, 8, 20 + i), "#a49a78", 0.55)
        elif b["k"] == "volcano":
            pinta(circulo(cx, cy, r * 0.95, 8, 30 + i), "#6e5650", 0.75)
        elif b["k"] == "dusk":
            pinta(circulo(cx, cy, r, 8, 40 + i), "#7a62a8", 0.55)
        elif b["k"] == "lake":
            m = circulo(cx, cy, r * 0.85, 6, 50 + i)
            orilla = circulo(cx, cy, r * 0.85 + 1.6, 6, 50 + i) & ~m
            pinta(orilla, "#e6d496")
            pinta(m, "#4a86c8")
            pinta(m & circulo(cx - 2, cy - 2, r * 0.45, 0, 0), "#6aa4d8")

    # ---- objetos (árboles, montañas, volcanes), de atrás hacia adelante
    objs = []
    for i, b in enumerate(biomas):
        cx, cy, r = b["x"] + OX, b["y"], b["r"]
        if b["k"] in ("forest", "dusk"):
            cant = int(r * r * 0.11)
            for _ in range(cant):
                a, rr = rng.random() * 6.283, r * 0.88 * np.sqrt(rng.random())
                objs.append(("arbol" if b["k"] == "forest" else "seco", cx + np.cos(a) * rr, cy + np.sin(a) * rr * 0.9))
        elif b["k"] == "mount":
            cant = max(3, int(r / 4))
            for _ in range(cant):
                a, rr = rng.random() * 6.283, r * 0.65 * np.sqrt(rng.random())
                objs.append(("monte", cx + np.cos(a) * rr, cy + np.sin(a) * rr * 0.8, 7 + rng.random() * 6))
            objs.append(("monte", cx, cy + 2, 13 + r / 5))
        elif b["k"] == "volcano":
            for _ in range(max(2, int(r / 8))):
                a, rr = rng.random() * 6.283, r * 0.7 * np.sqrt(rng.random())
                objs.append(("monte_o", cx + np.cos(a) * rr, cy + np.sin(a) * rr * 0.8, 6 + rng.random() * 4))
            objs.append(("volcan", cx, cy + 4, 12 + r / 4))
    # árboles sueltos por el pasto
    for _ in range(90):
        x, y = rng.integers(0, W), rng.integers(0, H)
        if tierra[y, x] and sd[y, x] > 6 and rng.random() < 0.5:
            objs.append(("arbol", float(x), float(y)))
    objs.sort(key=lambda o: o[2])

    def px(x, y, col):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < W and 0 <= y < H:
            img[y, x] = hexc(col) if isinstance(col, str) else col

    for o in objs:
        k, x, y = o[0], o[1], o[2]
        ix, iy = int(round(x)), int(round(y))
        if not (0 <= ix < W and 0 <= iy < H) or not tierra[iy, ix]:
            continue
        if k == "arbol":
            px(ix, iy, "#5a3a20")
            for dy, fila in enumerate(["  ### ", " #####", " ##o##", "  ### "][::-1]):
                pass
            # copa redonda 5x4 con borde oscuro y brillo
            forma = [(-1, -4), (0, -4), (1, -4), (-2, -3), (-1, -3), (0, -3), (1, -3), (2, -3),
                     (-2, -2), (-1, -2), (0, -2), (1, -2), (2, -2), (-1, -1), (0, -1), (1, -1)]
            for dx, dy in forma:
                px(ix + dx, iy + dy, "#1e4a24")
            for dx, dy in [(-1, -3), (0, -3), (1, -3), (-1, -2), (0, -2), (1, -2), (0, -1)]:
                px(ix + dx, iy + dy, "#3c8a3a")
            px(ix - 1, iy - 3, "#6ab850")
            px(ix, iy - 3, "#5aa848")
        elif k == "seco":
            px(ix, iy, "#3a2a40")
            px(ix, iy - 1, "#3a2a40")
            px(ix, iy - 2, "#4a3a58")
            px(ix - 1, iy - 3, "#4a3a58")
            px(ix + 1, iy - 3, "#4a3a58")
            px(ix, iy - 3, "#5a4a70")
        elif k in ("monte", "monte_o", "volcan"):
            h = int(o[3])
            claro, oscuro, linea = {"monte": ("#b8a888", "#7c6c58", "#4a3e34"),
                                    "monte_o": ("#8a6a60", "#5a4240", "#2e2024"),
                                    "volcan": ("#8a5040", "#5a3028", "#2a1614")}[k]
            for dy in range(int(h) + 1):
                w = dy * 0.95
                yy = iy - h + dy
                for xx in range(int(round(x - w)), int(round(x + w)) + 1):
                    if k == "volcan" and dy < 3 and abs(xx - x) < 2.2:
                        continue
                    lado = claro if xx < x - 0.3 else oscuro
                    px(xx, yy, lado)
                px(x - w, yy, linea)
                px(x + w, yy, linea)
            for xx in range(int(round(x - h)), int(round(x + h)) + 1):
                px(xx, iy, linea)
            if k == "monte" and h > 10:
                for dy in range(0, 3):
                    for xx in range(int(round(x - dy)), int(round(x + dy)) + 1):
                        px(xx, iy - h + dy, "#f4f4f8" if xx <= x else "#c8d0e0")
            if k == "volcan":
                for xx in range(int(round(x - 2)), int(round(x + 2)) + 1):
                    px(xx, iy - h + 2, "#ff8a30")
                px(x, iy - h + 1, "#ffd060")
                for dy in range(3, int(h * 0.7)):   # río de lava
                    px(x + 1 + (dy % 3 == 0), iy - h + dy, "#e85a20")
                for s in range(6):                  # humo
                    px(x - 1 + (s % 3), iy - h - 2 - s * 1.5, (130 + s * 12, 120 + s * 12, 130 + s * 12))

    # ---- rocas en el mar y olitas quietas
    for _ in range(14):
        x, y = rng.integers(0, W), rng.integers(0, H)
        if sd[y, x] < -8:
            px(x, y, "#4a5060")
            px(x + 1, y, "#6a7080")
            px(x, y - 1, "#8a90a0")
            px(x - 1, y + 1, "#d8eef8")
            px(x + 2, y + 1, "#d8eef8")
    for _ in range(70):
        x, y = rng.integers(0, W - 3), rng.integers(0, H)
        if sd[y, x] < -6 and sd[y, min(W - 1, x + 3)] < -6:
            for dx in range(3):
                px(x + dx, y - (dx == 1), "#8ec0e8")

    # ---- rosa de los vientos (abajo a la derecha, sobre el mar)
    cx, cy = 396, 146
    for d in range(1, 9):
        px(cx, cy - d, "#f4ecd0" if d < 8 else "#e84848")
        px(cx, cy + d, "#c8b890")
        px(cx - d * 0.75, cy, "#c8b890")
        px(cx + d * 0.75, cy, "#c8b890")
    for d in range(1, 4):
        for s in (-1, 1):
            px(cx + s * d, cy - d, "#a89870")
            px(cx + s * d, cy + d, "#a89870")
    px(cx, cy, "#ffffff")
    for xx, yy in [(-1, -12), (0, -12), (1, -12), (-1, -13), (1, -13), (-1, -14), (0, -14), (1, -14)]:
        pass
    # N
    for dy in range(4):
        px(cx - 1, cy - 15 + dy, "#f4ecd0")
        px(cx + 1, cy - 15 + dy, "#f4ecd0")
    px(cx, cy - 14, "#f4ecd0")

    # ---- viñeta suave en los bordes
    vx = np.minimum(xs, W - 1 - xs) / 40.0
    vy = np.minimum(ys, H - 1 - ys) / 30.0
    v = np.clip(np.minimum(vx, vy), 0, 1)
    img *= (0.72 + 0.28 * v)[..., None]

    out = np.clip(img, 0, 255).astype(np.uint8)
    dest = os.path.join(GODOT, "arte/menu/mapa_region.png")
    Image.fromarray(out).save(dest)
    print("listo:", dest)


if __name__ == "__main__":
    main()
