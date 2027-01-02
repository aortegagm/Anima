# Repinta el suelo de un mapa desde su plano actual (godot/datos/mapas/<id>.json), para cuando el
# plano se editó a mano (p. ej., Pueblo Alba agrandado) y el suelo pintado ya no calza.
# Uso: python3 juego-godot/blender/repintar.py pueblo_alba [otro ...]
import os, sys, json
sys.path.insert(0, os.path.dirname(__file__))
os.environ.setdefault('PYTHONHASHSEED', '0')
from convertir import pintar_exterior, pintar_cueva, pintar_interior, guardar_png, OUT

for mid in sys.argv[1:]:
    L = json.load(open(os.path.join(OUT, mid + '.json')))
    m = {'id': mid, 'rows': L['rows'], 'volcanic': L.get('volcan', False), 'w': L['w']}
    t = L['tipo']
    img = pintar_exterior(m, L['deco']) if t == 'exterior' else (pintar_cueva(m) if t == 'cueva' else pintar_interior(m))
    guardar_png(img, L['suelo'])
    print('repintado', L['suelo'], img.shape)
