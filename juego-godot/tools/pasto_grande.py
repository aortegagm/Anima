#!/usr/bin/env python3
"""Pasto de afuera de los mapas sin cuadritos repetidos: 8x8 casillas (256x160), que se repite sin
costuras, con manchones orgánicos en la misma paleta del pasto del juego.
Salida: godot/arte/tex3d/pasto_grande.png. Uso: python3 tools/pasto_grande.py"""
import os
import numpy as np
from PIL import Image

W, H = 256, 160
rng = np.random.default_rng(3)
PAL = [(73, 142, 55), (79, 154, 60), (98, 173, 70), (118, 191, 80), (140, 204, 92)]


def ruido_periodico(cx, cy, semilla, oct=3):
    r = np.random.default_rng(semilla)
    ys, xs = np.mgrid[0:H, 0:W].astype(float)
    out = np.zeros((H, W))
    amp, tot = 1.0, 0.0
    for o in range(oct):
        gx, gy = cx * 2 ** o, cy * 2 ** o
        g = r.random((gy, gx))
        fx, fy = xs / W * gx, ys / H * gy
        x0, y0 = np.floor(fx).astype(int), np.floor(fy).astype(int)
        tx, ty = fx - x0, fy - y0
        tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
        a = g[y0 % gy, x0 % gx] * (1 - tx) + g[y0 % gy, (x0 + 1) % gx] * tx
        b = g[(y0 + 1) % gy, x0 % gx] * (1 - tx) + g[(y0 + 1) % gy, (x0 + 1) % gx] * tx
        out += (a * (1 - ty) + b * ty) * amp
        tot += amp
        amp *= 0.5
    return out / tot


n = ruido_periodico(6, 4, 1)
n2 = ruido_periodico(16, 10, 2, 2)
ys, xs = np.mgrid[0:H, 0:W]
dither = (xs + ys) % 2
v = n * 0.75 + n2 * 0.25 + (dither - 0.5) * 0.035
idx = np.clip(((v - 0.28) / 0.44 * 4.0), 0, 3.99).astype(int) + (v > 0.7)
idx = np.clip(idx, 0, 4)
img = np.array(PAL, dtype=np.uint8)[idx]
# pastitos (dos rayitas oscuras) y puntitos claros
for _ in range(140):
    x, y = rng.integers(0, W), rng.integers(1, H)
    c = np.array(PAL[max(0, idx[y, x] - 2)], dtype=np.uint8)
    img[y, x] = c
    img[(y - 1) % H, x] = c
    img[y, (x + 2) % W] = c
    img[(y - 1) % H, (x + 2) % W] = c
for _ in range(90):
    x, y = rng.integers(0, W), rng.integers(0, H)
    img[y, x] = PAL[min(4, idx[y, x] + 2)]
Image.fromarray(img).save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "arte", "tex3d", "pasto_grande.png"))
print("listo")
