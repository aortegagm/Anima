# Poses que PixelLab no tiene (hablar, animar), hechas en Blender con el modelo de cubitos
# armado desde los dibujos de PixelLab de cada personaje. Salen con los mismos píxeles.
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
import vox, numpy as np
from PIL import Image
from mathutils import Euler
OUT = '/home/user/proto2/godot/arte/gente'
TMP = '/tmp/claude-0/s/846284419936/scratchpad/rtmp/p.png'
GENTE = {'player': 'player', 'abuela': 'oldwoman', 'nino': 'kid2', 'tomas': 'youngster', 'chica': 'lass'}
only = sys.argv[1:] or list(GENTE)
ARMS = {'player', 'abuela', 'nino'}   # Tomás tiene las manos en los bolsillos; a la chica el pelo le tapa los brazos

def zero(o):
    for k in ('torso', 'cabeza', 'brazoR', 'brazoL'):
        o[k].rotation_euler = Euler((0, 0, 0))
    o['cabeza'].location = o['_cab0'].copy()
    o['root'].location.z = 0

def pose(o, act, f, side, arms=True):
    zero(o)
    # de frente el giro «en el plano» es sobre Y; de lado (raíz girada 90°) es sobre X local
    ax = 0 if side else 1
    def arm(k, ang):
        e = [0, 0, 0]; e[ax] = ang; o[k].rotation_euler = Euler(e)
    if act == 'hablar':
        o['cabeza'].location.z -= (0, 1, 0, 1)[f]
        if arms and not side: arm('brazoL', (0.0, -0.45, -0.7, -0.35)[f])
    elif act == 'animar':
        a = (2.7, 2.35)[f]
        if arms and not side:
            arm('brazoR', a); arm('brazoL', -a)
        o['root'].location.z = (2, 0)[f]
        o['cabeza'].location.z -= (0, 1)[f]

def save(img, key, act, view, i):
    d = f'{OUT}/{key}'; os.makedirs(d, exist_ok=True)
    Image.fromarray(img).save(f'{d}/{act}_{view}_{i}.png')

for key in only:
    src = GENTE[key]
    F, S, B = vox.views('personajes', src)
    m = vox.Model(F, S, B)
    lab, piv = vox.human_parts(m, src)
    vox.scene(64)
    o = m.build(lab, piv)
    o['_cab0'] = o['cabeza'].location.copy()
    for side, rz, views in ((False, 0, ('frente',)), (True, math.pi / 2, ('lado', 'izq'))):
        o['root'].rotation_euler = Euler((0, 0, rz))
        for act, n in ((('hablar', 4),) if side else (('hablar', 4), ('animar', 2))):
            for f in range(n):
                pose(o, act, f, side, key in ARMS)
                img = vox.clean(vox.render(TMP), outline=(34, 26, 34))
                save(img, key, act, views[0], f)
                if len(views) > 1: save(img[:, ::-1].copy(), key, act, views[1], f)
    print(key, 'ok')
