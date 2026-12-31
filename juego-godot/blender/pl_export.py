# Copia los dibujos de PixelLab de Ánima al formato de la prueba en Godot:
# un PNG por cuadro, arte/<carpeta>/<clave>/<accion>_<vista>_<i>.png
# PixelLab dibuja «lado» mirando al oeste: eso es «izq»; «lado» (este) es su espejo.
import os, sys
import numpy as np
from PIL import Image
A = '/home/user/Anima/assets'
OUT = '' + os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'godot', 'arte') + ''
GENTE = {'player': 'player', 'abuela': 'oldwoman', 'nino': 'kid2', 'tomas': 'youngster', 'chica': 'lass'}
ANIMAS = ['ignito', 'burbujo']

def strip(p):
    im = np.asarray(Image.open(p).convert('RGBA')); h = im.shape[0]
    return [im[:, i * h:(i + 1) * h] for i in range(im.shape[1] // h)]

def put(folder, key, act, view, frames):
    d = f'{OUT}/{folder}/{key}'; os.makedirs(d, exist_ok=True)
    for i, f in enumerate(frames):
        Image.fromarray(f).save(f'{d}/{act}_{view}_{i}.png')

def export(folder, key, src):
    for fn in sorted(os.listdir(src)):
        if not fn.endswith('.png') or fn == 'icono.png': continue
        act, view = fn[:-4].rsplit('_', 1)
        fr = strip(f'{src}/{fn}')
        if act in ('caminar', 'correr') and len(fr) == 9: fr = fr[1:]   # el cuadro 0 es la pose quieta
        if act == 'reposo': act = 'respirar'                           # 5 cuadros; «reposo» es el primero
        views = {'frente': 'frente', 'espalda': 'espalda', 'lado': 'izq'}
        put(folder, key, act, views[view], fr)
        if view == 'lado': put(folder, key, act, 'lado', [f[:, ::-1].copy() for f in fr])
        if act == 'respirar':
            put(folder, key, 'reposo', views[view], fr[:1])
            if view == 'lado': put(folder, key, 'reposo', 'lado', [fr[0][:, ::-1].copy()])

for k, src in GENTE.items(): export('gente', k, f'{A}/personajes/{src}')
for k in ANIMAS: export('animas', k, f'{A}/animas/{k}')
print('ok')
