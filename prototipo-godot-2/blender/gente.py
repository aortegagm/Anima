# Personajes humanos (estilo chibi) para la prueba de Ánima.
# Uso: python gente.py [nombre ...]   -> godot/arte/gente/<nombre>/<accion>_<vista>_<n>.png
import sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
import kit
from kit import mat, ball, box, cyl, capsule, empty
from mathutils import Euler

OUT = os.path.join(os.path.dirname(__file__), '..', 'godot', 'arte', 'gente')

LOOKS = {
    # protagonista: gorra blanca, chaqueta verde azulado, mochila amarilla (igual que en Ánima)
    'player': dict(skin='#f2c29a', hair='#4a3020', hair_style='short', cap='#f4f4ee', cap_brim='#2f8f8a',
                   top='#2f8f8a', top2='#e8e8e0', bottom='#2c3550', shoes='#c84848', pack='#e8b830'),
    'abuela': dict(skin='#eec4a4', hair='#e8e4ea', hair_style='bun', top='#9a78b8', bottom='#9a78b8',
                   dress=True, shoes='#5a4a5a', glasses=True, shawl='#c8b0d8'),
    'nino':   dict(skin='#e8b48a', hair='#2a1c14', hair_style='spiky', top='#e86a3a', top2='#f0d040',
                   bottom='#4a6ab0', shoes='#f4f4f4', shorts=True),
    'chica':  dict(skin='#f4ccaa', hair='#c8602a', hair_style='pony', top='#f2a0b8', bottom='#3a3a60',
                   shoes='#3a3a60', skirt='#3a3a60'),
    'tomas':  dict(skin='#e0a880', hair='#20283a', hair_style='short', cap='#3a68c8', cap_brim='#3a68c8',
                   top='#3a68c8', top2='#f4f4ee', bottom='#d8c8a0', shoes='#5a3a2a', shorts=True),
}

VIEWS = {'frente': 0.0, 'lado': math.pi / 2, 'espalda': math.pi, 'izq': -math.pi / 2}
# 'lado' = mirando a la derecha (este); 'izq' = mirando a la izquierda (oeste)

def build(L):
    root = empty('root')
    body = empty('body', (0, 0, 0), root)
    skin = mat('skin', L['skin'])
    hair = mat('hair', L['hair'])
    top = mat('top', L['top'])
    bottom = mat('bottom', L['bottom'])
    shoes = mat('shoes', L['shoes'])
    eye = mat('eye', '#1c1420')
    R = {'root': root, 'body': body}
    # piernas
    for s, side in ((-1, 'L'), (1, 'R')):
        leg = capsule('leg' + side, 0.095, 0.36, skin if L.get('shorts') else bottom, parent=body, loc=(0.12 * s, 0, 0.6))
        if L.get('shorts'):
            cyl('short' + side, 0.115, 0.16, bottom, loc=(0, 0, -0.06), parent=leg)
        ball('shoe' + side, 0.12, shoes, loc=(0, -0.05, -0.42), scale=(0.9, 1.35, 0.7), parent=leg)
        R['leg' + side] = leg
    # torso
    torso = empty('torso', (0, 0, 0.6), body); R['torso'] = torso
    box('chest', (0.46, 0.3, 0.5), top, loc=(0, 0, 0.25), parent=torso, bevel=0.07)
    if L.get('top2'):
        box('shirt', (0.16, 0.05, 0.42), mat('top2', L['top2']), loc=(0, -0.15, 0.25), parent=torso)
    if L.get('dress'):
        cyl('dress', 0.4, 0.62, top, loc=(0, 0, 0.02), parent=torso, r2=0.24)
    if L.get('skirt'):
        cyl('skirt', 0.34, 0.24, mat('skirt', L['skirt']), loc=(0, 0, 0.02), parent=torso, r2=0.25)
    if L.get('shawl'):
        cyl('shawl', 0.3, 0.14, mat('shawl', L['shawl']), loc=(0, 0, 0.47), parent=torso, r2=0.2)
    if L.get('pack'):
        pk = mat('pack', L['pack'])
        box('pack', (0.38, 0.2, 0.4), pk, loc=(0, 0.23, 0.27), parent=torso, bevel=0.06)
        box('strapL', (0.06, 0.32, 0.05), pk, loc=(-0.15, 0.02, 0.48), parent=torso)
        box('strapR', (0.06, 0.32, 0.05), pk, loc=(0.15, 0.02, 0.48), parent=torso)
    # brazos
    for s, side in ((-1, 'L'), (1, 'R')):
        arm = capsule('arm' + side, 0.085, 0.3, top, parent=torso, loc=(0.29 * s, 0, 0.44))
        ball('hand' + side, 0.095, skin, loc=(0, 0, -0.36), parent=arm, seg=12)
        R['arm' + side] = arm
    # cabeza
    head = empty('head', (0, 0, 0.5), torso); R['head'] = head
    ball('skull', 0.4, skin, loc=(0, 0, 0.36), parent=head)
    eyes = empty('eyes', (0, 0, 0), head); R['eyes'] = eyes
    for s in (-1, 1):
        e = ball('eye%d' % s, 1, eye, loc=(0.14 * s, -0.355, 0.33), scale=(0.055, 0.04, 0.085), parent=eyes, seg=12)
        R.setdefault('eye_objs', []).append(e)
    ball('boca', 1, mat('boca', '#a04a4a'), loc=(0, -0.375, 0.2), scale=(0.05, 0.02, 0.018), parent=head, seg=8)
    for s2 in (-1, 1):
        ball('mejilla%d' % s2, 1, mat('mejilla', '#f0a090'), loc=(0.22 * s2, -0.32, 0.23), scale=(0.05, 0.02, 0.03), parent=head, seg=8)
    if L.get('glasses'):
        gl = mat('glasses', '#c8c8d0')
        for s in (-1, 1):
            cyl('lens%d' % s, 0.085, 0.02, gl, loc=(0.14 * s, -0.39, 0.34), rot=(math.pi / 2, 0, 0), parent=head)
    st = L['hair_style']
    if st in ('short', 'spiky', 'pony', 'bun') and not L.get('cap'):
        ball('hair', 0.43, hair, loc=(0, 0.06, 0.47), scale=(1.0, 1.0, 0.86), parent=head)
        ball('hairback', 0.39, hair, loc=(0, 0.13, 0.31), parent=head)
        # flequillo
        ball('fringe', 0.3, hair, loc=(0, -0.24, 0.55), scale=(1.25, 0.55, 0.45), parent=head)
    if st == 'spiky':
        for i, (x, z) in enumerate(((-0.2, 0.75), (0, 0.84), (0.2, 0.75), (0.1, 0.8))):
            cyl('spike%d' % i, 0.11, 0.24, hair, loc=(x, 0.02, z), r2=0.0, rot=(0.3, x, 0), parent=head)
    if st == 'pony':
        ball('pony', 0.15, hair, loc=(0, 0.42, 0.4), scale=(0.8, 0.8, 1.6), parent=head)
        ball('tie', 0.07, mat('tie', '#f04070'), loc=(0, 0.36, 0.52), parent=head)
    if st == 'bun':
        ball('bun', 0.18, hair, loc=(0, 0.18, 0.86), parent=head)
    if L.get('cap'):
        ball('hairback', 0.39, hair, loc=(0, 0.13, 0.31), parent=head)
        for s2 in (-1, 1):
            ball('sideburn%d' % s2, 0.14, hair, loc=(0.32 * s2, -0.05, 0.42), scale=(0.6, 1, 1), parent=head)
        cp = mat('cap', L['cap'])
        ball('cap', 0.43, cp, loc=(0, 0.02, 0.5), scale=(1.02, 1.02, 0.72), parent=head)
        box('brim', (0.44, 0.26, 0.05), mat('brim', L['cap_brim']), loc=(0, -0.42, 0.56), rot=(0.18, 0, 0), parent=head, bevel=0.02)
    return R

def pose(R, action, f, n):
    """Pone la pose del cuadro f de n."""
    for k in ('legL', 'legR', 'armL', 'armR', 'head', 'torso'):
        R[k].rotation_euler = Euler((0, 0, 0))
    R['body'].location.z = 0
    R['legL'].location.z = R['legR'].location.z = 0.6
    R['eyes'].scale = (1, 1, 1)
    R['armL'].rotation_euler = Euler((0, -0.12, 0)); R['armR'].rotation_euler = Euler((0, 0.12, 0))
    if action == 'caminar':
        p = 2 * math.pi * f / n
        a = math.sin(p)
        R['legL'].rotation_euler.x = 0.62 * a
        R['legR'].rotation_euler.x = -0.62 * a
        R['legL'].location.z = 0.6 + 0.09 * max(0.0, -a)
        R['legR'].location.z = 0.6 + 0.09 * max(0.0, a)
        R['armL'].rotation_euler.x = -0.55 * a
        R['armR'].rotation_euler.x = 0.55 * a
        R['body'].location.z = 0.045 * abs(math.cos(p))
        R['torso'].rotation_euler.x = -0.05
    elif action == 'reposo':
        pass
    elif action == 'parpadeo':
        R['eyes'].scale = (1, 1, 0.18)
    elif action == 'mirar':     # gesto lento: gira la cabeza (f=0 izquierda, f=1 derecha)
        R['head'].rotation_euler.z = 0.45 if f == 0 else -0.45
    elif action == 'hablar':    # asiente y gesticula
        R['head'].rotation_euler.x = (0.12, -0.04, 0.1, 0.0)[f % 4]
        R['armR'].rotation_euler = Euler((-0.9 - 0.3 * (f % 2), 0.2, 0))
    elif action == 'lanzar':    # lanza la esfera: atrás, arriba, adelante, final
        k = [(1.2, 0.2), (2.6, 0.1), (-1.4, -0.1), (-0.6, 0.0)][f]
        R['armR'].rotation_euler = Euler((k[0], 0.15, 0))
        R['torso'].rotation_euler.x = k[1] * -1
        R['legL'].rotation_euler.x = -0.3 if f >= 2 else 0.2
    elif action == 'animar':    # celebra con el brazo en alto (2 cuadros)
        R['armR'].rotation_euler = Euler((-2.9 if f == 0 else -2.6, 0.3, 0))
        R['body'].location.z = 0.06 if f == 0 else 0.0

ACTIONS = {'reposo': 1, 'parpadeo': 1, 'mirar': 2, 'caminar': 8, 'hablar': 4, 'lanzar': 4, 'animar': 2}

def run(name, views=VIEWS, actions=ACTIONS):
    kit.reset()
    R = build(LOOKS[name])
    for vname, rz in views.items():
        R['root'].rotation_euler = Euler((0, 0, rz))
        for act, n in actions.items():
            for f in range(n):
                pose(R, act, f, n)
                kit.render_sprite(os.path.join(OUT, name, '%s_%s_%d.png' % (act, vname, f)), 56, 72, (28, 67), elev=kit.CHAR_ELEV)

if __name__ == '__main__':
    names = sys.argv[1:] or list(LOOKS)
    quick = os.environ.get('QUICK')
    for nm in names:
        if quick:
            run(nm, views={'frente': 0, 'lado': math.pi / 2, 'espalda': math.pi}, actions={'reposo': 1, 'caminar': 8})
        else:
            run(nm)
        print('listo', nm)
