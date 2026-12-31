# Personajes del juego en JavaScript (assets/personajes) al formato de Godot (arte/gente/<k>/<acción>_<vista>_<i>.png).
# En JS «lado» mira al oeste (izq); «lado» en Godot es su espejo. Se corre con python3 (sin Blender).
import os, sys
from PIL import Image
SRC = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'personajes')
DST = os.path.join(os.path.dirname(__file__), '..', 'godot', 'arte', 'gente')

def tira(k, act, v):
    p = os.path.join(SRC, k, f'{act}_{v}.png')
    if not os.path.exists(p): return []
    im = Image.open(p).convert('RGBA'); h = im.height
    return [im.crop((i * h, 0, i * h + h, h)) for i in range(im.width // h)]

def guardar(k, act, v, fr):
    for i, f in enumerate(fr):
        f.save(os.path.join(DST, k, f'{act}_{v}_{i}.png'))

for k in sys.argv[1:]:
    os.makedirs(os.path.join(DST, k), exist_ok=True)
    for v in ('frente', 'espalda', 'lado'):
        rep = tira(k, 'reposo', v); cam = tira(k, 'caminar', v); par = tira(k, 'parpadeo', v); lan = tira(k, 'lanzar', v)
        if v == 'lado':
            pares = [('izq', lambda f: f), ('lado', lambda f: f.transpose(Image.FLIP_LEFT_RIGHT))]
        else:
            pares = [(v, lambda f: f)]
        for vv, tr in pares:
            if rep:
                guardar(k, 'reposo', vv, [tr(rep[0])]); guardar(k, 'respirar', vv, [tr(f) for f in rep])
            if cam:
                guardar(k, 'caminar', vv, [tr(f) for f in (cam[1:] if len(cam) == 9 else cam)])
            if par: guardar(k, 'parpadeo', vv, [tr(par[0])])
            if lan: guardar(k, 'lanzar', vv, [tr(f) for f in lan])
    print('listo', k, len(os.listdir(os.path.join(DST, k))))
